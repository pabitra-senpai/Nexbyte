package io.nexbyte.app

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import androidx.core.content.ContextCompat

/**
 * Keeps the app process alive while downloads run (foreground service with a
 * progress notification). The downloads themselves run in EngineBridge.
 */
class DownloadService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val gen = intent?.getIntExtra("gen", -1) ?: -1
        if (gen < 0 || gen != generation) {
            // stop() happened while this start was still in flight: no stale notification.
            stopSelf()
            return START_NOT_STICKY
        }
        val count = intent?.getIntExtra("count", 1) ?: 1
        val percent = intent?.getIntExtra("percent", 0) ?: 0
        val text = intent?.getStringExtra("text") ?: "Downloading"
        val notification = Notifier.progress(this, text, percent, count)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(Notifier.PROGRESS_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(Notifier.PROGRESS_ID, notification)
            }
            // Only now is the service really in the foreground.
            foreground = true
            startRequestedAt = 0L
        } catch (e: Exception) {
            // The system refused (for example a background start limit). Say so, so the next
            // update asks again instead of believing the service is running.
            foreground = false
            startRequestedAt = 0L
            stopSelf()
        }
        return START_NOT_STICKY
    }

    /**
     * The app was swiped away from recents. Downloads keep running in the background
     * (the service is `stopWithTask="false"`), so the notification stays and the
     * results are written to `nx_done.jsonl` for the next launch to pick up.
     */
    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        foreground = false
        startRequestedAt = 0L
        super.onDestroy()
    }

    companion object {
        /** True only between a successful startForeground() and onDestroy() / stop(). */
        @Volatile
        private var foreground = false

        /** Uptime (ms) of the last startForegroundService() call that has not arrived yet; 0 = none. */
        @Volatile
        private var startRequestedAt = 0L

        /** Invalidates starts that are still in flight when stop() is called. */
        @Volatile
        private var generation = 0

        fun update(ctx: Context, count: Int, percent: Int, text: String) {
            try {
                val now = SystemClock.elapsedRealtime()
                when (decideServiceAction(foreground, startRequestedAt, now)) {
                    ServiceAction.UPDATE_NOTIFICATION -> Notifier.notifyProgress(ctx, text, percent, count)
                    ServiceAction.WAIT -> Unit
                    ServiceAction.START -> {
                        val gen = ++generation
                        startRequestedAt = now
                        val intent = Intent(ctx, DownloadService::class.java)
                            .putExtra("gen", gen)
                            .putExtra("count", count)
                            .putExtra("percent", percent)
                            .putExtra("text", text)
                        ContextCompat.startForegroundService(ctx, intent)
                    }
                }
            } catch (e: Exception) {
                // Starting a foreground service can be refused by the system; downloads keep running.
                // The request is forgotten so the next update tries again.
                startRequestedAt = 0L
            }
        }

        fun stop(ctx: Context) {
            generation++ // any start already requested is now stale
            foreground = false
            startRequestedAt = 0L
            try {
                ctx.stopService(Intent(ctx, DownloadService::class.java))
            } catch (e: Exception) {
            }
            Notifier.cancelProgress(ctx)
        }
    }
}
