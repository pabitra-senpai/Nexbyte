package io.nexbyte.app

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.content.ContextCompat

/**
 * Keeps the app process alive while downloads run (foreground service with a
 * progress notification). The downloads themselves run in EngineBridge.
 */
class DownloadService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val count = intent?.getIntExtra("count", 1) ?: 1
        val percent = intent?.getIntExtra("percent", 0) ?: 0
        val text = intent?.getStringExtra("text") ?: "Downloading"
        val notification = Notifier.progress(this, text, percent, count)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(Notifier.PROGRESS_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(Notifier.PROGRESS_ID, notification)
        }
        running = true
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
        running = false
        super.onDestroy()
    }

    companion object {
        @Volatile
        private var running = false

        fun update(ctx: Context, count: Int, percent: Int, text: String) {
            try {
                if (running) {
                    Notifier.notifyProgress(ctx, text, percent, count)
                } else {
                    val intent = Intent(ctx, DownloadService::class.java)
                        .putExtra("count", count)
                        .putExtra("percent", percent)
                        .putExtra("text", text)
                    ContextCompat.startForegroundService(ctx, intent)
                }
            } catch (e: Exception) {
                // Starting a foreground service can be refused by the system; downloads keep running.
            }
        }

        fun stop(ctx: Context) {
            running = false
            try {
                ctx.stopService(Intent(ctx, DownloadService::class.java))
            } catch (e: Exception) {
            }
            Notifier.cancelProgress(ctx)
        }
    }
}
