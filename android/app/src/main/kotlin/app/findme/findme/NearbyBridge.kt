package app.findme.findme

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Nearby buzz (lib/features/nearby/data/nearby_notifier.dart is the other end, channel "findme/notify"): Dart decides
 * that a friend came near and sends the words; this only shows them on the "nearby" notification channel, one
 * notification per friend (a newer one replaces it), and a tap opens the app. Attached to every engine with
 * [TripBridge.attach], the screenless boot one too, because the tracker may run without a screen.
 */
object NearbyBridge {
    const val CHANNEL = "findme/notify"
    const val NEARBY = "nearby"
    private const val NEARBY_OWN = "nearby_own_sound"

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "nearby" -> {
                    val id = call.argument<String>("id") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    result.success(show(app, id, title, body))
                }
                else -> result.notImplemented()
            }
        }
    }

    /** false: notifications are off for the app (Android 13+ permission not given), nothing shown. */
    private fun show(c: Context, id: String, title: String, body: String): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val manager = c.getSystemService(NotificationManager::class.java) ?: return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(NEARBY, c.getString(R.string.nearby_channel), NotificationManager.IMPORTANCE_DEFAULT)
            channel.description = c.getString(R.string.nearby_channel_description)
            manager.createNotificationChannel(channel) // a no-op after the first time; the user's settings stay
        }
        // A sound of the user's own: the app plays it, and the notification itself stays silent.
        val sound = SoundBridge.ownFor(c, SoundBridge.NEARBY, NEARBY)
        val own = sound != null && SoundBridge.play(c, sound, SoundBridge.Tone.NEARBY)
        val open = PendingIntent.getActivity(
            c,
            id.hashCode(),
            Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val on = if (own) {
                SoundBridge.channel(c, NEARBY_OWN, R.string.nearby_channel, NotificationManager.IMPORTANCE_DEFAULT)
            } else {
                NEARBY
            }
            Notification.Builder(c, on)
        } else {
            Notification.Builder(c)
        }
        val n = builder
            .setSmallIcon(R.drawable.ic_notify)
            .setColor(c.getColor(R.color.notify))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(open)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_SOCIAL)
            .build()
        manager.notify(NEARBY, id.hashCode(), n)
        return true
    }
}
