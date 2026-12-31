package app.findme.findme

import android.Manifest
import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.location.ActivityRecognition
import com.google.android.gms.location.ActivityTransition
import com.google.android.gms.location.ActivityTransitionRequest
import com.google.android.gms.location.ActivityTransitionResult
import com.google.android.gms.location.DetectedActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The sensors behind "More accurate location" (lib/features/tracker/data/sense_channel.dart is the other end, channel
 * "findme/sense"; what they mean is decided in Dart, lib/features/tracker/domain/motion_sense.dart). Runs only while that
 * switch is on and GPS runs, and keeps nothing on disk:
 * - Google Play services' activity detection: still, on foot, or riding (physical activity permission);
 * - the step sensor: when the last step was (the same permission);
 * - the air pressure sensor: a mean every 5 s, kept until Dart asks (no permission).
 * Each works without the others. All of it runs on the main thread: the sensors and the receiver have no other handler.
 */
object MotionSense : SensorEventListener {
    const val CHANNEL = "findme/sense"
    private const val TAG = "MotionSense"
    private const val ACTION = "app.findme.findme.ACTIVITY"
    private const val SLICE_NS = 5_000_000_000L
    private const val BATCH_US = 10_000_000
    private const val STEP_BATCH_US = 5_000_000

    /** A day of pressure: Dart asks with each fix, and lying at home there may be none for hours. */
    private const val MAX_AIR = 17_280

    private var manager: SensorManager? = null
    private var receiver: BroadcastReceiver? = null
    private var pending: PendingIntent? = null

    private var activity: String? = null
    private var activityAt = 0L // elapsed ns, like all times here
    private var stepAt = 0L

    private var sliceStart = 0L
    private var sliceSum = 0.0
    private var sliceCount = 0
    private val airAt = ArrayDeque<Long>()
    private val air = ArrayDeque<Double>()

    /** Before Android 10 the permission comes with the install. */
    fun allowed(c: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            c.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    start(app)
                    result.success(null)
                }
                "stop" -> {
                    stop(app)
                    result.success(null)
                }
                "read" -> result.success(read())
                "parts" -> {
                    val sm = app.getSystemService(SensorManager::class.java)
                    result.success(
                        mapOf(
                            "allowed" to allowed(app),
                            "steps" to (sm?.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR) != null),
                            "air" to (sm?.getDefaultSensor(Sensor.TYPE_PRESSURE) != null),
                        ),
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun start(c: Context) {
        stop(c)
        val sm = c.getSystemService(SensorManager::class.java)
        manager = sm
        sm?.getDefaultSensor(Sensor.TYPE_PRESSURE)?.let { sm.registerListener(this, it, 1_000_000, BATCH_US) }
        if (!allowed(c)) return
        sm?.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)?.let {
            sm.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL, STEP_BATCH_US)
        }
        watchActivity(c)
    }

    private fun stop(c: Context) {
        manager?.unregisterListener(this)
        manager = null
        pending?.let { p ->
            try {
                ActivityRecognition.getClient(c).removeActivityTransitionUpdates(p)
            } catch (e: Exception) {
                Log.w(TAG, "still watching: ${e.javaClass.simpleName}") // it dies with the receiver below
            }
        }
        pending = null
        receiver?.let { c.unregisterReceiver(it) }
        receiver = null
        activity = null
        stepAt = 0L
        sliceStart = 0L
        sliceSum = 0.0
        sliceCount = 0
        airAt.clear()
        air.clear()
    }

    /** Registered here and not in the manifest, so an activity change never starts an app that is not running. */
    @SuppressLint("MissingPermission", "UnspecifiedRegisterReceiverFlag") // start() checks; the flag exists since Android 13
    private fun watchActivity(c: Context) {
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (receiver !== this) return
                for (e in ActivityTransitionResult.extractResult(intent)?.transitionEvents ?: return) {
                    activity = when (e.activityType) {
                        DetectedActivity.STILL -> "still"
                        DetectedActivity.WALKING, DetectedActivity.RUNNING -> "foot"
                        else -> "ride"
                    }
                    activityAt = e.elapsedRealTimeNanos
                }
            }
        }
        val filter = IntentFilter(ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            c.registerReceiver(r, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            c.registerReceiver(r, filter)
        }
        receiver = r
        // Mutable: Play services writes the activity into it. The package keeps it inside this app.
        val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        val p = PendingIntent.getBroadcast(
            c,
            0,
            Intent(ACTION).setPackage(c.packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or mutable,
        )
        pending = p
        val enter = listOf(
            DetectedActivity.STILL,
            DetectedActivity.WALKING,
            DetectedActivity.RUNNING,
            DetectedActivity.ON_BICYCLE,
            DetectedActivity.IN_VEHICLE,
        ).map {
            ActivityTransition.Builder()
                .setActivityType(it)
                .setActivityTransition(ActivityTransition.ACTIVITY_TRANSITION_ENTER)
                .build()
        }
        try {
            ActivityRecognition.getClient(c)
                .requestActivityTransitionUpdates(ActivityTransitionRequest(enter), p)
                .addOnFailureListener { Log.w(TAG, "no activity detection: ${it.javaClass.simpleName}") }
        } catch (e: Exception) { // no Play services, or the permission went away: steps and pressure go on
            Log.w(TAG, "no activity detection: ${e.javaClass.simpleName}")
        }
    }

    private fun read(): Map<String, Any?> {
        val elapsed = SystemClock.elapsedRealtimeNanos()
        val wall = System.currentTimeMillis()
        fun ms(t: Long) = wall - (elapsed - t) / 1_000_000
        val out = mapOf(
            "activity" to activity,
            "activitySince" to if (activity == null) null else ms(activityAt),
            "lastStep" to if (stepAt == 0L) null else ms(stepAt),
            "airAt" to airAt.map { ms(it) },
            "air" to air.toList(),
        )
        airAt.clear()
        air.clear()
        return out
    }

    override fun onSensorChanged(e: SensorEvent) {
        when (e.sensor.type) {
            Sensor.TYPE_STEP_DETECTOR -> stepAt = e.timestamp
            Sensor.TYPE_PRESSURE -> pressure(e.timestamp, e.values[0].toDouble())
        }
    }

    private fun pressure(t: Long, hPa: Double) {
        if (sliceCount > 0 && t - sliceStart >= SLICE_NS) {
            airAt.addLast(sliceStart + SLICE_NS / 2)
            air.addLast(sliceSum / sliceCount)
            if (air.size > MAX_AIR) {
                airAt.removeFirst()
                air.removeFirst()
            }
            sliceCount = 0
            sliceSum = 0.0
        }
        if (sliceCount == 0) sliceStart = t
        sliceSum += hPa
        sliceCount++
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
