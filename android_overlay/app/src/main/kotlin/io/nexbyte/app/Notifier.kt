package io.nexbyte.app

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

object Notifier {
    const val PROGRESS_CHANNEL = "nexbyte_progress"
    const val DONE_CHANNEL = "nexbyte_done"
    const val PROGRESS_ID = 4101

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(PROGRESS_CHANNEL, "Downloads in progress", NotificationManager.IMPORTANCE_LOW)
        )
        nm.createNotificationChannel(
            NotificationChannel(DONE_CHANNEL, "Completed downloads", NotificationManager.IMPORTANCE_DEFAULT)
        )
    }

    private fun openAppIntent(ctx: Context): PendingIntent {
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: Intent()
        return PendingIntent.getActivity(
            ctx, 0, launch, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    fun progress(ctx: Context, text: String, percent: Int, count: Int): Notification =
        NotificationCompat.Builder(ctx, PROGRESS_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_download)
            .setContentTitle(if (count > 1) "Downloading $count files" else "Nexbyte")
            .setContentText(text)
            .setProgress(100, percent, false)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openAppIntent(ctx))
            .build()

    @SuppressLint("MissingPermission")
    fun notifyProgress(ctx: Context, text: String, percent: Int, count: Int) {
        try {
            NotificationManagerCompat.from(ctx).notify(PROGRESS_ID, progress(ctx, text, percent, count))
        } catch (e: SecurityException) {
            // Notification permission not granted: downloads still work.
        }
    }

    fun cancelProgress(ctx: Context) {
        try {
            NotificationManagerCompat.from(ctx).cancel(PROGRESS_ID)
        } catch (e: Exception) {
        }
    }

    @SuppressLint("MissingPermission")
    fun done(ctx: Context, title: String) {
        try {
            val n = NotificationCompat.Builder(ctx, DONE_CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_download)
                .setContentTitle("Download complete")
                .setContentText(title)
                .setAutoCancel(true)
                .setContentIntent(openAppIntent(ctx))
                .build()
            NotificationManagerCompat.from(ctx).notify(System.currentTimeMillis().toInt(), n)
        } catch (e: SecurityException) {
        }
    }
}
