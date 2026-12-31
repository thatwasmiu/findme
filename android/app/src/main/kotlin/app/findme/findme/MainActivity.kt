package app.findme.findme

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.service.quicksettings.TileService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /**
     * One engine for the life of the process, not one per screen. An engine the activity made itself dies with it,
     * so swiping the app away from Recents would stop Dart, and with it geolocator's service: no more recording, and
     * no more home-screen widget updates. An engine handed over here survives, and the next screen reattaches to it.
     *
     * If [BootReceiver] started a screenless engine after a reboot, stop it first: two engines would both write the
     * tracker's queue file. This screen's engine resumes tracking itself.
     * ponytail: a fix the boot engine was writing at this moment can be lost; run `main` in that engine if gaps show up.
     */
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(BootReceiver.ENGINE)?.destroy()
        cache.remove(BootReceiver.ENGINE)
        UploadBridge.stop() // the same for photos: this screen's engine goes on with them
        CallBridge.stopEngine() // and for a call that rings: Dart asks for it again ("take")
        return cache.get(ENGINE)
            ?: FlutterEngine(context.applicationContext).also {
                TripBridge.attach(context, it)
                cache.put(ENGINE, it)
            }
    }

    /**
     * The engine outlives this screen, so Dart must not hear "detached" when Android destroys it (a while in the
     * background, or Back): Flutter goes from detached straight to resumed, without the onShow that wakes the map
     * (MapLibre sleeps from onHide to onShow) and the polling. Without it Dart stays "paused", and comes back normally.
     */
    override fun shouldDispatchAppLifecycleState(): Boolean = !isDestroyed

    override fun onCreate(savedInstanceState: Bundle?) {
        askPicker(intent)
        if (savedInstanceState == null) askAnswer(intent)
        remindersChannel(this)
        CallBridge.channels(this)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        askPicker(intent)
        askAnswer(intent)
    }

    private var sensing: MethodChannel.Result? = null // waits for the permission prompt

    /** "More accurate location" asks for physical activity (sense_channel.dart): only a screen can. */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ASK_SENSE).setMethodCallHandler { call, result ->
            when {
                call.method != "ask" -> result.notImplemented()
                MotionSense.allowed(this) || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q -> result.success(true)
                else -> {
                    sensing?.success(false)
                    sensing = result
                    requestPermissions(arrayOf(Manifest.permission.ACTIVITY_RECOGNITION), SENSE_REQUEST)
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ASK_SENSE).setMethodCallHandler(null)
        sensing?.success(false)
        sensing = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        if (requestCode == SENSE_REQUEST) {
            sensing?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            sensing = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onResume() {
        super.onResume()
        if (CallBridge.talk != null) TalkService.follow(this) // Android may have refused it before the app was on the screen
    }

    /** Answer on the ringing notification. */
    private fun askAnswer(intent: Intent?) {
        if (intent?.getBooleanExtra(CallBridge.EXTRA_ANSWER, false) != true) return
        intent.removeExtra(CallBridge.EXTRA_ANSWER)
        CallBridge.answer(this)
    }

    /** The tile's long-press (or a tap that needs a screen): open the trip presets. */
    private fun askPicker(intent: Intent?) {
        if (intent?.action != TileService.ACTION_QS_TILE_PREFERENCES &&
            intent?.getBooleanExtra(TripBridge.EXTRA_PICKER, false) != true
        ) {
            return
        }
        val running = FlutterEngineCache.getInstance().get(ENGINE)
        if (running != null) TripBridge.command(running, "picker") else TripBridge.pickerAsked = true
    }

    companion object {
        const val ENGINE = "findme.app"
        const val REMINDERS = "reminders"
        private const val ASK_SENSE = "findme/sense.ask"
        private const val SENSE_REQUEST = 7301

        /**
         * Push notifications (a trip reached its end, a share link expired) arrive on this channel; the server names it
         * (`channel_id: reminders`) and the manifest makes it FCM's default. Making it again is a no-op; its name and
         * importance stay as the user left them in Settings.
         */
        fun remindersChannel(c: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = c.getSystemService(NotificationManager::class.java) ?: return
            val channel = NotificationChannel(
                REMINDERS,
                c.getString(R.string.reminders_channel),
                NotificationManager.IMPORTANCE_DEFAULT,
            )
            channel.description = c.getString(R.string.reminders_channel_description)
            manager.createNotificationChannel(channel)
        }
    }
}
