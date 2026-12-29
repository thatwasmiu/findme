package app.findme.findme

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel

/**
 * Voice calls on Android (lib/features/calls/data/call_channel.dart is the other end, channel "findme/calls"). Dart holds
 * the call: the broker, WebRTC, who may do what. This side does what only Android can:
 * - a push of kind "call" ([CallPushReceiver]) rings ([RingService]) and wakes Dart: the app's engine if there is one, else a
 *   screenless one on `callRing` in lib/main.dart;
 * - Answer opens the app, Decline goes to Dart ([CallActionReceiver]);
 * - while a call lasts, [TalkService] keeps the microphone on when the app is left, with a notification to hang up.
 * Nothing about a call is written on the phone or in its log.
 */
object CallBridge {
    const val CHANNEL = "findme/calls"
    const val ENGINE = "findme.calls"
    const val RINGING = "calls"
    const val ONGOING = "ongoing_call"
    private const val RINGING_OWN = "calls_own_sound"
    private val RING_PATTERN = longArrayOf(0, 900, 900)
    const val EXTRA_ANSWER = "findme.answerCall"
    const val ACTION_DECLINE = "app.findme.call.DECLINE"
    const val ACTION_HANG_UP = "app.findme.call.HANG_UP"
    private const val TAG = "FindMeCalls"
    private const val MISSED = "missed_call"

    /** Dart gets this long to tell the caller "no" before the ringing service goes anyway. */
    private const val DECLINE_MS = 10_000L

    /** One ring: what the push said, and whether Answer was tapped. */
    class Ring(val ticket: String, val untilMs: Long, val name: String?, val label: String?) {
        @Volatile
        var answered = false

        fun toMap(): Map<String, Any?> = mapOf(
            "ticket" to ticket,
            "until" to (untilMs / 1000).toString(),
            "name" to name,
            "label" to label,
            "answered" to answered,
        )

        /** "Lan · “Bà ngoại”" for someone on a share link, else the friend's name. */
        fun who(c: Context): String {
            val n = name ?: c.getString(R.string.call_someone)
            return if (label == null) n else "$n · “$label”"
        }
    }

    /** The ring now, until Dart says it is over. Main thread only, as everything here. */
    var ring: Ring? = null
        private set

    /** This ring plays the user's own sound ([SoundBridge]), so its notification stays silent. */
    var ownRing = false
        private set

    private val main = Handler(Looper.getMainLooper())
    private val late = Runnable { appContext?.let { over(it, missed = true) } }
    private var appContext: Context? = null
    private var tone: ToneGenerator? = null

    /** What [TalkService] should show; null: no call. */
    var talk: Talk? = null
        private set

    class Talk(val name: String, val speaker: Boolean, val sinceMs: Long?)

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "take" -> result.success(ring?.takeIf { it.untilMs > System.currentTimeMillis() || it.answered }?.toMap())
                "over" -> {
                    result.success(null)
                    // After this call has returned: it may end the very engine that made it.
                    val ticket = call.argument<String>("ticket")
                    val missed = call.argument<Boolean>("missed") ?: false
                    main.post {
                        if (ring?.ticket == ticket) {
                            over(app, missed)
                        } else if (missed) {
                            missed(app, null) // rang during another call
                        }
                    }
                }
                "talking" -> {
                    talk = Talk(
                        call.argument<String>("name") ?: "",
                        call.argument<Boolean>("speaker") ?: false,
                        call.argument<Number>("since")?.toLong(),
                    )
                    TalkService.follow(app)
                    result.success(null)
                }
                "ended" -> {
                    talk = null
                    setTone(false)
                    TalkService.follow(app)
                    result.success(null)
                }
                "tone" -> {
                    setTone(call.arguments as? Boolean ?: false)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** A push says someone calls. */
    fun ringing(context: Context, r: Ring) {
        val app = context.applicationContext
        appContext = app
        val left = r.untilMs - System.currentTimeMillis()
        if (left <= 0) return missed(app, r) // the phone was off or far from any network
        val engine = FlutterEngineCache.getInstance().get(MainActivity.ENGINE)
        if (ring != null || talk != null) {
            // Busy: only Dart knows how to tell the caller. The ring that is on stays.
            engine?.let { say(it, "ring", r) }
            return
        }
        ring = r
        channels(app)
        val sound = SoundBridge.ownFor(app, SoundBridge.CALL, RINGING)
        ownRing = sound != null && SoundBridge.play(app, sound, SoundBridge.Tone.RING)
        main.postDelayed(late, left)
        RingService.start(app)
        if (engine != null) {
            say(engine, "ring", r)
        } else {
            stopEngine()
            TripBridge.startHeadless(app, "callRing", key = ENGINE)
        }
    }

    /** Answer was tapped and the app is coming up: its engine takes the call. */
    fun answer(context: Context) {
        val r = ring ?: return
        r.answered = true
        main.removeCallbacks(late)
        RingService.stop(context)
        FlutterEngineCache.getInstance().get(MainActivity.ENGINE)?.let { say(it, "answer", r) } // else Dart asks: "take"
    }

    fun decline(context: Context) {
        val r = ring ?: return
        val cache = FlutterEngineCache.getInstance()
        val engine = cache.get(MainActivity.ENGINE) ?: cache.get(ENGINE) ?: return over(context, missed = false)
        RingService.hush()
        main.removeCallbacks(late)
        main.postDelayed({ if (ring === r) over(context.applicationContext, missed = false) }, DECLINE_MS)
        say(engine, "decline", r)
    }

    fun hangUp() {
        FlutterEngineCache.getInstance().get(MainActivity.ENGINE)?.let { say(it, "hangUp", null) }
    }

    private fun over(c: Context, missed: Boolean) {
        val r = ring ?: return
        ring = null
        main.removeCallbacks(late)
        RingService.stop(c)
        stopEngine()
        if (missed) missed(c, r)
    }

    private fun say(engine: FlutterEngine, method: String, r: Ring?) =
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).invokeMethod(method, r?.toMap())

    /** Ends the screenless engine; also when the app opens, whose own engine takes the ring over (main thread). */
    fun stopEngine() {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ENGINE)?.destroy()
        cache.remove(ENGINE)
    }

    private fun setTone(on: Boolean) {
        tone?.release()
        tone = null
        if (!on) return
        try {
            tone = ToneGenerator(AudioManager.STREAM_VOICE_CALL, 60).also { it.startTone(ToneGenerator.TONE_SUP_RINGTONE) }
        } catch (e: RuntimeException) {
            Log.w(TAG, "no tone: ${e.javaClass.simpleName}") // the screen still says that it rings
        }
    }

    // ---- notifications ----

    fun channels(c: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = c.getSystemService(NotificationManager::class.java) ?: return
        val rings = NotificationChannel(RINGING, c.getString(R.string.calls_channel), NotificationManager.IMPORTANCE_HIGH)
        rings.description = c.getString(R.string.calls_channel_description)
        rings.setSound(
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        rings.enableVibration(true)
        rings.vibrationPattern = RING_PATTERN
        rings.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        val on = NotificationChannel(ONGOING, c.getString(R.string.ongoing_channel), NotificationManager.IMPORTANCE_LOW)
        on.setShowBadge(false)
        manager.createNotificationChannel(rings) // a no-op after the first time; the user's settings stay
        manager.createNotificationChannel(on)
    }

    /** Where the ring's notification goes. */
    fun ringChannel(c: Context): String = if (ownRing) {
        SoundBridge.channel(c, RINGING_OWN, R.string.calls_channel, NotificationManager.IMPORTANCE_HIGH, RING_PATTERN)
    } else {
        RINGING
    }

    fun builder(c: Context, channel: String): Notification.Builder {
        channels(c)
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(c, channel) else Notification.Builder(c)
        return b.setSmallIcon(R.drawable.ic_notify).setColor(c.getColor(R.color.notify))
    }

    /** Opens the app; [answer]: and picks up. */
    fun open(c: Context, answer: Boolean): PendingIntent = PendingIntent.getActivity(
        c,
        if (answer) 11 else 10,
        Intent(c, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(EXTRA_ANSWER, answer),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    fun act(c: Context, action: String): PendingIntent = PendingIntent.getBroadcast(
        c,
        12,
        Intent(c, CallActionReceiver::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** "Missed call", quietly, on the reminders channel. */
    private fun missed(c: Context, r: Ring?) {
        MainActivity.remindersChannel(c)
        val n = builder(c, MainActivity.REMINDERS)
            .setContentTitle(c.getString(R.string.call_missed))
            .setContentText(r?.who(c) ?: c.getString(R.string.call_missed_busy))
            .setCategory(if (Build.VERSION.SDK_INT >= 31) Notification.CATEGORY_MISSED_CALL else Notification.CATEGORY_CALL)
            .setContentIntent(open(c, answer = false))
            .setAutoCancel(true)
            .build()
        c.getSystemService(NotificationManager::class.java)?.notify(MISSED, 1, n)
    }
}

/**
 * The push itself, next to firebase_messaging's own receiver (which leaves a data-only message alone while the app is
 * closed). Only Google Play services may send this broadcast (the permission in the manifest).
 */
class CallPushReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val x = intent.extras ?: return
        if (x.getString("kind") != "call") return
        val ticket = x.getString("ticket") ?: return
        val until = x.getString("until")?.toLongOrNull() ?: return
        CallBridge.ringing(
            context,
            CallBridge.Ring(
                ticket,
                until * 1000,
                x.getString("name")?.trim()?.ifEmpty { null },
                x.getString("label")?.trim()?.ifEmpty { null },
            ),
        )
    }
}

/** Decline and Hang up on the notifications. */
class CallActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            CallBridge.ACTION_DECLINE -> CallBridge.decline(context)
            CallBridge.ACTION_HANG_UP -> CallBridge.hangUp()
        }
    }
}
