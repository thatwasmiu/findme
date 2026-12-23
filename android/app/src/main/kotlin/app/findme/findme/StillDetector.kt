package app.findme.findme

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.sqrt

/**
 * Has the phone lain still? (lib/features/tracker/data/motion_channel.dart is the other end, channel "findme/motion".)
 * Watches the accelerometer at 5 Hz, batched by the sensor hub for up to 10 s, so it costs next to no battery and
 * no permission. In every 5 s slice the size of the acceleration (gravity included) must stay within [CALM] m/s² of
 * itself; a slice that swings more is movement: a step, a bump in the road, picking the phone up.
 * "stillSince": since when no slice moved (wall clock, ms), or null while moving, before the first full slice, or when
 * no reading came for [STALE_NS] (Android may stop sensors for apps in the background): Dart then holds nothing.
 */
object StillDetector : SensorEventListener {
    const val CHANNEL = "findme/motion"
    private const val CALM = 0.5f
    private const val SLICE_NS = 5_000_000_000L
    private const val STALE_NS = 60_000_000_000L

    private var manager: SensorManager? = null
    private var on = false
    private var sliceStart = 0L
    private var sliceMin = Float.MAX_VALUE
    private var sliceMax = -Float.MAX_VALUE
    private var lastMove = 0L // elapsed ns: the start of the last slice that moved (or of watching)
    private var lastEvent = 0L
    private var calmSlices = 0

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> result.success(start(app))
                "stop" -> {
                    stop()
                    result.success(null)
                }
                "stillSince" -> result.success(stillSince())
                else -> result.notImplemented()
            }
        }
    }

    @Synchronized
    private fun start(c: Context): Boolean {
        if (on) return true
        val sm = c.getSystemService(SensorManager::class.java) ?: return false
        val acc = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return false
        reset(SystemClock.elapsedRealtimeNanos())
        on = sm.registerListener(this, acc, 200_000, 10_000_000)
        if (on) manager = sm
        return on
    }

    @Synchronized
    private fun stop() {
        manager?.unregisterListener(this)
        manager = null
        on = false
    }

    private fun reset(now: Long) {
        sliceStart = now
        sliceMin = Float.MAX_VALUE
        sliceMax = -Float.MAX_VALUE
        lastMove = now
        lastEvent = 0L
        calmSlices = 0
    }

    @Synchronized
    private fun stillSince(): Long? {
        if (!on || calmSlices == 0) return null
        val now = SystemClock.elapsedRealtimeNanos()
        if (now - lastEvent > STALE_NS) return null
        return System.currentTimeMillis() - (now - lastMove) / 1_000_000
    }

    @Synchronized
    override fun onSensorChanged(e: SensorEvent) {
        val (x, y, z) = Triple(e.values[0], e.values[1], e.values[2])
        val g = sqrt(x * x + y * y + z * z)
        val t = e.timestamp
        lastEvent = SystemClock.elapsedRealtimeNanos() // batched events are older than now; "fresh" means it arrived
        if (t - sliceStart >= SLICE_NS) {
            if (sliceMax - sliceMin > CALM) {
                lastMove = t
                calmSlices = 0
            } else if (sliceMax >= sliceMin) {
                calmSlices++
            }
            sliceStart = t
            sliceMin = Float.MAX_VALUE
            sliceMax = -Float.MAX_VALUE
        }
        if (g < sliceMin) sliceMin = g
        if (g > sliceMax) sliceMax = g
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
