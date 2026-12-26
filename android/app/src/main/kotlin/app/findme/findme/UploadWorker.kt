package app.findme.findme

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Photos of pins going up while nobody looks (lib/features/pins/data/upload_channel.dart is the other end, channel
 * "findme/uploads"). Dart sends them. Android runs this worker when there is a connection and, as long as it runs,
 * keeps the process awake; it only makes sure that Dart is at work: the app's engine if there is one ("go"), else a
 * screenless one on `photoUploads` in lib/main.dart. A worker may run for 10 minutes; Android then stops it and runs
 * it again later, and Dart goes on from where the server says it stopped. No notification, no foreground service.
 */
class UploadWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        val turn = UploadBridge.begin(applicationContext)
        try {
            val started = System.nanoTime()
            while (!isStopped && !turn.done.await(1, TimeUnit.SECONDS)) {
                // Nobody is signed in on the open app: photos wait for the next sign-in, which asks for a new worker.
                if (!turn.heard && System.nanoTime() - started > SILENCE_NS) return Result.success()
            }
            return if (turn.done.count > 0 || turn.left) Result.retry() else Result.success()
        } finally {
            UploadBridge.end(turn)
        }
    }

    private companion object {
        const val SILENCE_NS = 60_000_000_000L
    }
}

object UploadBridge {
    const val CHANNEL = "findme/uploads"
    const val ENGINE = "findme.uploads"
    private const val WORK = "findme.uploads"

    /** One run of the worker, until Dart says it has stopped sending. */
    class Turn {
        val done = CountDownLatch(1)

        /** Dart answered: it is there. */
        @Volatile
        var heard = false

        /** Photos still wait for a connection. */
        @Volatile
        var left = false
    }

    @Volatile
    private var turn: Turn? = null

    private val main = Handler(Looper.getMainLooper())

    fun attach(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "wanted" -> {
                    want(app)
                    result.success(null)
                }
                "settled" -> {
                    settled(app, call.arguments as? Boolean ?: false)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Run the worker now, or when there is a connection. One at a time: a new photo starts the waiting time over. */
    private fun want(c: Context) {
        val work = OneTimeWorkRequest.Builder(UploadWorker::class.java)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
            .build()
        WorkManager.getInstance(c).enqueueUniqueWork(WORK, ExistingWorkPolicy.REPLACE, work)
    }

    private fun settled(c: Context, left: Boolean) {
        val now = turn
        if (now != null) {
            now.left = left
            now.done.countDown()
        } else if (!left) {
            WorkManager.getInstance(c).cancelUniqueWork(WORK) // nothing waits any more
        }
    }

    /** Worker thread. Dart and its engines live on the main one. */
    fun begin(c: Context): Turn {
        val mine = Turn()
        turn = mine
        main.post {
            if (turn !== mine) return@post
            val cache = FlutterEngineCache.getInstance()
            val app = cache.get(MainActivity.ENGINE)
            if (app != null) {
                go(app, mine)
            } else {
                // Not the tracker's screenless engine: that one does not know about photos, and may be running.
                // One left by a worker that was stopped goes: this one starts from what is on disk.
                stop()
                TripBridge.startHeadless(c, "photoUploads", key = ENGINE)
                mine.heard = true
            }
        }
        return mine
    }

    private fun go(engine: FlutterEngine, mine: Turn) =
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).invokeMethod(
            "go",
            null,
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    mine.heard = true
                }

                override fun error(code: String, message: String?, details: Any?) = Unit

                override fun notImplemented() = Unit
            },
        )

    fun end(mine: Turn) {
        if (turn === mine) turn = null
        main.post { if (turn == null) stop() }
    }

    /** Ends the screenless engine; also when the app opens, whose own engine then sends (main thread). */
    fun stop() {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ENGINE)?.destroy()
        cache.remove(ENGINE)
    }
}
