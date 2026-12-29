package app.findme.findme

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.app.Person
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.RingtoneManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log

private const val TAG = "FindMeCalls"
private const val RING_ID = 41
private const val TALK_ID = 42

/**
 * The phone rings: a notification that sounds like a phone call until it is answered, declined or over (45 seconds), and
 * keeps the process up meanwhile. A short service (Android 14+): it needs no permission of its own.
 * No full-screen page over the lock screen: that takes a permission Google Play gives to calling apps only, and the app's
 * first screen is a private map. On a locked phone, Answer asks for the unlock, then picks up.
 */
class RingService : Service() {
    private var awake: PowerManager.WakeLock? = null
    private var lit: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        live = this
        val r = CallBridge.ring
        // startForeground must follow every start, also when the ring is over by now.
        val shown = foreground(if (r == null) quiet(this) else notification(this, r, inService = true))
        if (r == null || !shown) {
            stopSelf()
            if (r != null) alone(this, r)
            return START_NOT_STICKY
        }
        stayAwake()
        return START_NOT_STICKY
    }

    private fun foreground(n: Notification): Boolean = try {
        when {
            Build.VERSION.SDK_INT >= 34 -> startForeground(RING_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SHORT_SERVICE)
            Build.VERSION.SDK_INT >= 29 -> startForeground(RING_ID, n, 0) // "short service" is not known there
            else -> startForeground(RING_ID, n)
        }
        true
    } catch (e: RuntimeException) {
        Log.w(TAG, "ringing without a service: ${e.javaClass.simpleName}")
        false
    }

    /** The processor stays on for Dart, and the screen comes on where Android lets an app do that. */
    private fun stayAwake() {
        if (awake != null) return
        val power = getSystemService(PowerManager::class.java) ?: return
        awake = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "findme:ring").also { it.acquire(60_000) }
        @Suppress("DEPRECATION")
        val bright = PowerManager.SCREEN_DIM_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP
        try {
            lit = power.newWakeLock(bright, "findme:ring-screen").also { it.acquire(20_000) }
        } catch (e: RuntimeException) {
            Log.w(TAG, "screen stays off: ${e.javaClass.simpleName}")
        }
    }

    /** Android 14+ ends a short service after 3 minutes; the ring is long over by then. */
    override fun onTimeout(startId: Int) {
        stopSelf()
    }

    override fun onDestroy() {
        if (live === this) live = null
        for (w in listOf(awake, lit)) if (w?.isHeld == true) w.release()
        super.onDestroy()
    }

    companion object {
        private var live: RingService? = null

        fun start(c: Context) {
            val i = Intent(c, RingService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) c.startForegroundService(i) else c.startService(i)
            } catch (e: RuntimeException) {
                // Android refused a start from the background (the push came late, or with a low priority).
                Log.w(TAG, "ringing without a service: ${e.javaClass.simpleName}")
                CallBridge.ring?.let { alone(c, it) }
            }
        }

        fun stop(c: Context) {
            if (CallBridge.ownRing) SoundBridge.stop()
            c.stopService(Intent(c, RingService::class.java))
            c.getSystemService(NotificationManager::class.java)?.cancel(RING_ID)
        }

        /** Declined: silent at once, but still up while Dart tells the caller. */
        fun hush() {
            if (CallBridge.ownRing) SoundBridge.stop()
            live?.let { it.foreground(quiet(it)) }
        }

        /** The same notification without the service. */
        private fun alone(c: Context, r: CallBridge.Ring) {
            c.getSystemService(NotificationManager::class.java)?.notify(RING_ID, notification(c, r, inService = false))
        }

        private fun quiet(c: Context): Notification = CallBridge.builder(c, CallBridge.ONGOING)
            .setContentTitle(c.getString(R.string.call_ending))
            .build()

        /** [inService]: Android takes the big Answer and Decline buttons only from a service. */
        private fun notification(c: Context, r: CallBridge.Ring, inService: Boolean): Notification {
            val decline = CallBridge.act(c, CallBridge.ACTION_DECLINE)
            val answer = CallBridge.open(c, answer = true)
            val b = CallBridge.builder(c, CallBridge.ringChannel(c))
                .setContentTitle(r.who(c))
                .setContentText(c.getString(R.string.call_incoming))
                .setContentIntent(CallBridge.open(c, answer = false))
                .setCategory(Notification.CATEGORY_CALL)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setOngoing(true)
            if (Build.VERSION.SDK_INT >= 31 && inService) {
                val who = Person.Builder().setName(r.who(c)).setImportant(true).build()
                b.setStyle(Notification.CallStyle.forIncomingCall(who, decline, answer))
            } else {
                b.addAction(button(c, R.string.call_decline, decline)).addAction(button(c, R.string.call_answer, answer))
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                @Suppress("DEPRECATION")
                b.setPriority(Notification.PRIORITY_MAX)
                    .setVibrate(longArrayOf(0, 900, 900))
                    .setSound(if (CallBridge.ownRing) null else RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE))
            } else {
                b.setTimeoutAfter((r.untilMs - System.currentTimeMillis()).coerceAtLeast(1_000))
            }
            val n = b.build()
            n.flags = n.flags or Notification.FLAG_INSISTENT // rings on, not once
            return n
        }
    }
}

internal fun button(c: Context, text: Int, tap: android.app.PendingIntent): Notification.Action =
    Notification.Action.Builder(null, c.getString(text), tap).build()

/**
 * A call is on: the microphone goes on working when the app is left, and the notification hangs up. Android gives the
 * microphone only to a service started while the app is on the screen, so Dart starts it right after picking up or calling.
 * Held to the ear, the screen goes dark (not with the speaker on).
 */
class TalkService : Service() {
    private var awake: PowerManager.WakeLock? = null
    private var ear: PowerManager.WakeLock? = null
    private var wifi: WifiManager.WifiLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        live = this
        val t = CallBridge.talk
        val n = notification(this, t)
        try {
            if (Build.VERSION.SDK_INT >= 30) {
                startForeground(TALK_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            } else {
                startForeground(TALK_ID, n)
            }
        } catch (e: RuntimeException) {
            // The app was not on the screen yet: MainActivity asks again when it is.
            Log.w(TAG, "no call service: ${e.javaClass.simpleName}")
            live = null
            stopSelf()
            return START_NOT_STICKY
        }
        if (t == null) stopSelf() else hold(t)
        return START_NOT_STICKY
    }

    private fun hold(t: CallBridge.Talk) {
        val power = getSystemService(PowerManager::class.java) ?: return
        if (awake == null) {
            awake = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "findme:call").also { it.acquire(LONGEST_MS) }
        }
        if (wifi == null) wifi = awakeWifi()
        val near = PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK
        if (t.speaker) {
            ear?.takeIf { it.isHeld }?.release()
        } else if (ear?.isHeld != true && power.isWakeLockLevelSupported(near)) {
            ear = power.newWakeLock(near, "findme:ear").also { it.acquire(LONGEST_MS) }
        }
    }

    /** Between packets Wi-Fi naps to save power, and the router holds the sound back meanwhile. Not during a call. */
    private fun awakeWifi(): WifiManager.WifiLock? {
        @Suppress("DEPRECATION") // from Android 14 on it means "low latency", which works only with the screen on
        val mode = if (Build.VERSION.SDK_INT >= 34) WifiManager.WIFI_MODE_FULL_LOW_LATENCY else WifiManager.WIFI_MODE_FULL_HIGH_PERF
        return try {
            applicationContext.getSystemService(WifiManager::class.java)?.createWifiLock(mode, "findme:call")?.also { it.acquire() }
        } catch (e: RuntimeException) {
            Log.w(TAG, "Wi-Fi may nap: ${e.javaClass.simpleName}") // the call goes on without it
            null
        }
    }

    private fun update(t: CallBridge.Talk) {
        getSystemService(NotificationManager::class.java)?.notify(TALK_ID, notification(this, t))
        hold(t)
    }

    override fun onDestroy() {
        if (live === this) live = null
        for (w in listOf(awake, ear)) if (w?.isHeld == true) w.release()
        wifi?.takeIf { it.isHeld }?.release()
        super.onDestroy()
    }

    companion object {
        /** The longest call (2 hours) and a little. */
        private const val LONGEST_MS = 2 * 3600_000L + 60_000L
        private var live: TalkService? = null

        /** Starts, updates or stops it, as [CallBridge.talk] says. */
        fun follow(c: Context) {
            val t = CallBridge.talk
            val on = live
            if (t == null) {
                c.stopService(Intent(c, TalkService::class.java))
                return
            }
            if (on != null) return on.update(t)
            if (c.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) return
            val i = Intent(c, TalkService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) c.startForegroundService(i) else c.startService(i)
            } catch (e: RuntimeException) {
                Log.w(TAG, "no call service: ${e.javaClass.simpleName}") // asked again in MainActivity.onResume
            }
        }

        private fun notification(c: Context, t: CallBridge.Talk?): Notification {
            val hangUp = CallBridge.act(c, CallBridge.ACTION_HANG_UP)
            val name = t?.name?.ifEmpty { null } ?: c.getString(R.string.call_someone)
            val b = CallBridge.builder(c, CallBridge.ONGOING)
                .setContentTitle(name)
                .setContentText(c.getString(R.string.call_ongoing))
                .setContentIntent(CallBridge.open(c, answer = false))
                .setCategory(Notification.CATEGORY_CALL)
                .setOngoing(true)
            t?.sinceMs?.let { b.setWhen(it).setShowWhen(true).setUsesChronometer(true) }
            if (Build.VERSION.SDK_INT >= 31) {
                b.setStyle(Notification.CallStyle.forOngoingCall(Person.Builder().setName(name).build(), hangUp))
                b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
            } else {
                b.addAction(button(c, R.string.call_hang_up, hangUp))
            }
            return b.build()
        }
    }
}
