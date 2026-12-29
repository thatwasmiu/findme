package app.findme.findme

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Sounds people import for a friend nearby and for a call (lib/features/looks/data/sounds.dart is the other end, channel
 * "findme/sounds"). Dart puts the picked file at `files/looks/sound-nearby` and `files/looks/sound-call`; no file there: the
 * phone's own sounds, exactly as before.
 *
 * Android fixes a notification channel's sound when the channel is made, and plays it from another app that can't read
 * this one's files. So the app plays the file itself, and the notification goes on a second channel without a sound
 * ([channel]). Only where the phone would have rung anyway ([ownFor]): ringer on, no Do Not Disturb, the usual channel not
 * muted or made silent by the user. In any other case, or when the file won't play, the usual channel does it all.
 */
object SoundBridge {
    const val CHANNEL = "findme/sounds"
    const val NEARBY = "nearby"
    const val CALL = "call"
    private const val TAG = "FindMeSounds"

    /** A friend nearby is a short sound, whatever the file's length; so is a try in the app's list. */
    private const val SHORT_MS = 8_000L

    private val main = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null
    private var audio: AudioManager? = null
    private val enough = Runnable { stop() }

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "check" -> {
                    val path = call.arguments as? String ?: ""
                    Thread {
                        val ok = plays(path)
                        main.post { result.success(ok) }
                    }.start()
                }
                "play" -> result.success(CallBridge.ring == null && play(app, File(call.arguments as? String ?: ""), Tone.TRY))
                "stop" -> {
                    if (CallBridge.ring == null) stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    enum class Tone { TRY, NEARBY, RING }

    /** The file picked for [kind], if it should sound now in place of the usual channel [usual]. */
    fun ownFor(c: Context, kind: String, usual: String): File? {
        val file = File(c.filesDir, "looks/sound-$kind")
        if (!file.isFile) return null
        if (CallBridge.talk != null || (kind != CALL && CallBridge.ring != null)) return null // a call comes first
        if (c.getSystemService(AudioManager::class.java)?.ringerMode != AudioManager.RINGER_MODE_NORMAL) return null
        val manager = c.getSystemService(NotificationManager::class.java) ?: return null
        if (manager.currentInterruptionFilter > NotificationManager.INTERRUPTION_FILTER_ALL) return null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = manager.getNotificationChannel(usual)
            if (channel != null && (channel.importance < NotificationManager.IMPORTANCE_DEFAULT || channel.sound == null)) return null
        }
        return file
    }

    /** The silent twin of a channel; its name says so in the phone's settings. */
    fun channel(c: Context, id: String, name: Int, importance: Int, vibration: LongArray? = null): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val twin = NotificationChannel(id, c.getString(R.string.own_sound_channel, c.getString(name)), importance)
            twin.setSound(null, null)
            if (vibration != null) {
                twin.enableVibration(true)
                twin.vibrationPattern = vibration
            }
            c.getSystemService(NotificationManager::class.java)?.createNotificationChannel(twin)
        }
        return id
    }

    /** False: it won't play, nothing sounds. A ring goes on until [stop]. Main thread only. */
    fun play(c: Context, file: File, tone: Tone): Boolean {
        stop()
        val ring = tone == Tone.RING
        val attributes = AudioAttributes.Builder()
            .setUsage(if (ring) AudioAttributes.USAGE_NOTIFICATION_RINGTONE else AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val p = MediaPlayer()
        try {
            p.setAudioAttributes(attributes)
            p.setDataSource(file.path)
            p.isLooping = ring
            p.setOnCompletionListener { stop() }
            p.setOnErrorListener { _, _, _ ->
                stop()
                true
            }
            p.prepare()
            p.start()
        } catch (e: Exception) {
            Log.w(TAG, "no sound: ${e.javaClass.simpleName}")
            p.release()
            return false
        }
        player = p
        if (!ring) main.postDelayed(enough, SHORT_MS)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val gain = if (ring) AudioManager.AUDIOFOCUS_GAIN_TRANSIENT else AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
            audio = c.getSystemService(AudioManager::class.java)
            focus = AudioFocusRequest.Builder(gain).setAudioAttributes(attributes).build().also { audio?.requestAudioFocus(it) }
        }
        return true
    }

    fun stop() {
        main.removeCallbacks(enough)
        player?.release()
        player = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) focus?.let { audio?.abandonAudioFocusRequest(it) }
        focus = null
    }

    /** A sound file this phone can play, and no video. */
    private fun plays(path: String): Boolean {
        val about = MediaMetadataRetriever()
        val p = MediaPlayer()
        return try {
            about.setDataSource(path)
            if (about.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_VIDEO) != null) return false
            p.setDataSource(path)
            p.prepare()
            p.duration > 0
        } catch (e: Exception) {
            false
        } finally {
            p.release()
            about.release()
        }
    }
}
