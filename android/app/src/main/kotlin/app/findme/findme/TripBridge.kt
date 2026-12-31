package app.findme.findme

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Build
import android.service.quicksettings.TileService
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Trip mode on Android (lib/features/tracker/data/trip_channel.dart is the other end, channel "findme/trip").
 * Dart owns the trip; this file only:
 * - sets the alarm that stops GPS at the trip's end ("sync"), and redraws the tile and the widget button;
 * - hands taps on the tile / widget and the alarm to Dart ("toggle", "expire"), in the engine that already runs,
 *   or in a new screenless one (never two engines: both would write the tracker's queue file).
 * State is read from Dart's own prefs (FlutterSharedPreferences, keys "flutter.findme.*").
 */
object TripBridge {
    const val CHANNEL = "findme/trip"
    const val ACTION_TOGGLE = "app.findme.trip.TOGGLE"
    const val ACTION_EXPIRE = "app.findme.trip.EXPIRE"
    const val EXTRA_PICKER = "findme.tripPicker"

    /** The app was opened by the tile's long-press before Dart ran: Dart asks once ("takePicker"). */
    @Volatile
    var pickerAsked = false

    private fun prefs(c: Context): SharedPreferences =
        c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    // Every account can start a trip now (travel-heatmap trips-and-sharing step 2): the tile and widget always offer it.
    @Suppress("UNUSED_PARAMETER")
    fun tripMode(c: Context) = true

    /** GPS is running (live, record or a trip): boot restarts it. */
    fun recording(c: Context) = prefs(c).getBoolean("flutter.findme.tracking", false)

    /** A trip runs (also one started offline): the tile and the widget show ⏹ only then. */
    fun onTrip(c: Context) = prefs(c).getString("flutter.findme.tripId", null) != null

    /**
     * A trip can start without a screen: location "all the time" is granted and the disclosure was accepted.
     * Otherwise the tap opens the app on the presets, which asks.
     */
    fun ready(c: Context): Boolean {
        val perm = if (Build.VERSION.SDK_INT >= 29) {
            Manifest.permission.ACCESS_BACKGROUND_LOCATION
        } else {
            Manifest.permission.ACCESS_FINE_LOCATION
        }
        return c.checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED &&
            prefs(c).getBoolean("flutter.findme.trackerDisclosure", false)
    }

    /**
     * "còn 42 phút" / "đến khi tắt" ("42 min left" / "until I stop"): same words as `tripLeft` in
     * lib/features/tracker/domain/trip.dart, from res/values(-vi)/strings.xml in the phone's language.
     */
    fun left(c: Context, nowMs: Long = System.currentTimeMillis()): String {
        val until = prefs(c).getLong("flutter.findme.tripUntil", 0L)
        if (until == 0L) return c.getString(R.string.trip_open)
        val s = (until - nowMs) / 1000
        val m = if (s <= 0) 0 else (s + 59) / 60
        if (m < 60) return c.getString(R.string.trip_min_left, m)
        val rest = m % 60
        return if (rest == 0L) {
            c.getString(R.string.trip_hours_left, m / 60)
        } else {
            c.getString(R.string.trip_hours_min_left, m / 60, rest)
        }
    }

    fun pickerIntent(c: Context): Intent =
        Intent(c, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            .putExtra(EXTRA_PICKER, true)

    /** Listens for Dart's calls on [engine] (and the motion watch's, [StillDetector]). Every engine this app makes gets it. */
    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        StillDetector.attach(app, engine)
        MotionSense.attach(app, engine)
        NearbyBridge.attach(app, engine) // nearby buzz shows from whichever engine runs the tracker
        UploadBridge.attach(app, engine)
        CallBridge.attach(app, engine)
        SoundBridge.attach(app, engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    schedule(app, (call.arguments as? Number)?.toLong())
                    refresh(app)
                    result.success(null)
                }
                "takePicker" -> {
                    result.success(pickerAsked)
                    pickerAsked = false
                }
                "notice" -> {
                    notice(app, call.argument<String>("title"), call.argument<String>("body"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** A notification from Dart, on the push channel. Without the permission Android shows nothing. */
    private fun notice(c: Context, title: String?, body: String?) {
        MainActivity.remindersChannel(c) // a start after a reboot has no MainActivity
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(c, MainActivity.REMINDERS)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(c)
        }
        val open = PendingIntent.getActivity(
            c,
            2,
            Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        c.getSystemService(NotificationManager::class.java)?.notify(
            1,
            b.setSmallIcon(R.drawable.ic_notify)
                .setColor(c.getColor(R.color.notify))
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build(),
        )
    }

    fun command(engine: FlutterEngine, cmd: String) =
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).invokeMethod(cmd, null)

    /** [cmd] to Dart: the engine that runs (the app's, else the screenless one), else a new screenless one. */
    fun send(context: Context, cmd: String) {
        val cache = FlutterEngineCache.getInstance()
        val engine = cache.get(MainActivity.ENGINE) ?: cache.get(BootReceiver.ENGINE)
        if (engine != null) {
            command(engine, cmd)
            return
        }
        if (cmd == "expire") {
            // Nothing runs, so GPS is already off. A reboot starts it again only for live or record (the trip is over).
            val p = prefs(context)
            val keep = p.getBoolean("flutter.findme.live", false) || p.getBoolean("flutter.findme.record", false)
            p.edit()
                .putBoolean("flutter.findme.tracking", keep)
                .remove("flutter.findme.tripId") // the server ends it at its own end; the tile shows no ⏹
                .remove("flutter.findme.tripUntil")
                .apply()
            refresh(context)
            return
        }
        startHeadless(context, "tripCommand", listOf(cmd))
    }

    /**
     * Dart without a screen, on [entrypoint] in lib/main.dart; lives until the process ends or the app opens
     * ([UploadBridge]'s, kept under its own [key], until its photos are sent; [CallBridge]'s until the ring is over).
     */
    fun startHeadless(
        context: Context,
        entrypoint: String,
        args: List<String>? = null,
        key: String = BootReceiver.ENGINE,
    ) {
        val app = context.applicationContext
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(app)
        loader.ensureInitializationComplete(app, null)
        val engine = FlutterEngine(app) // registers the plugins (geolocator binds its service here)
        attach(app, engine)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), entrypoint),
            args,
        )
        // Kept here so it is not garbage-collected; MainActivity replaces it with its own when the app opens.
        FlutterEngineCache.getInstance().put(key, engine)
    }

    // ponytail: inexact (setAndAllowWhileIdle, no exact-alarm permission): in doze it can ring ~10 min late. The server
    // window is exact anyway; ask for SCHEDULE_EXACT_ALARM if GPS staying on matters.
    private fun schedule(c: Context, atMs: Long?) {
        val am = c.getSystemService(AlarmManager::class.java) ?: return
        val pi = PendingIntent.getBroadcast(
            c,
            1,
            Intent(c, TripReceiver::class.java).setAction(ACTION_EXPIRE),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (atMs == null) am.cancel(pi) else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pi)
    }

    /** Redraws the tile (if its panel is open) and every widget from the prefs. */
    fun refresh(c: Context) {
        TripTileService.live?.render()
        if (Build.VERSION.SDK_INT >= 24) {
            TileService.requestListeningState(c, ComponentName(c, TripTileService::class.java))
        }
        val ids = AppWidgetManager.getInstance(c)
            .getAppWidgetIds(ComponentName(c, TrailWidgetProvider::class.java))
        if (ids.isEmpty()) return
        c.sendBroadcast(
            Intent(c, TrailWidgetProvider::class.java)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
        )
    }
}
