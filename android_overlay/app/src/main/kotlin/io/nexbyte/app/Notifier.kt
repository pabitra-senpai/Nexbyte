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

    /** One notification for every finished download: it is updated, never added to. */
    const val DONE_ID = 4102

    /** Buttons of the progress notification (handled by [NotificationActionReceiver]). */
    const val ACTION_PAUSE_ALL = "io.nexbyte.app.action.PAUSE_ALL"
    const val ACTION_CANCEL_ALL = "io.nexbyte.app.action.CANCEL_ALL"

    private const val PREFS = "nexbyte_notifications"
    private const val KEY_COUNT = "done_count"
    private const val KEY_RECENT = "done_recent"

    /** Titles listed in the expanded notification; the rest is shown as "+N more". */
    private const val MAX_LINES = 5

    private val doneLock = Any()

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

    private fun actionIntent(ctx: Context, action: String, requestCode: Int): PendingIntent {
        val intent = Intent(ctx, NotificationActionReceiver::class.java).setAction(action)
        return PendingIntent.getBroadcast(
            ctx, requestCode, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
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
            // Control the downloads without opening the app. The buttons go through
            // NotificationActionReceiver -> EngineBridge -> the app (see onNotificationAction).
            .addAction(0, if (count > 1) "Pause all" else "Pause", actionIntent(ctx, ACTION_PAUSE_ALL, 1))
            .addAction(0, if (count > 1) "Cancel all" else "Cancel", actionIntent(ctx, ACTION_CANCEL_ALL, 2))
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

    /** True while the "completed" notification is still in the shelf (not tapped, not swiped away). */
    private fun doneIsShowing(ctx: Context): Boolean = try {
        ctx.getSystemService(NotificationManager::class.java).activeNotifications.any { it.id == DONE_ID }
    } catch (e: Throwable) {
        false
    }

    /**
     * A download finished. All finished downloads share ONE notification that is updated:
     * "Download complete" for the first, then "N downloads complete" with the latest titles.
     * Once the person opens or dismisses it, the count starts again from 1.
     * A 200-video playlist therefore makes one notification, not 200.
     */
    @SuppressLint("MissingPermission")
    fun done(ctx: Context, title: String) {
        try {
            val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val (count, recent) = synchronized(doneLock) {
                // Read the "is showing" state under the same lock: two downloads finishing
                // together must not both start a new count from 1.
                val showing = doneIsShowing(ctx)
                val oldCount = if (showing) prefs.getInt(KEY_COUNT, 0) else 0
                val oldRecent = if (showing) {
                    prefs.getString(KEY_RECENT, "")?.split('\n')?.filter { it.isNotEmpty() } ?: emptyList()
                } else {
                    emptyList()
                }
                val newCount = oldCount + 1
                val newRecent = (listOf(title.replace('\n', ' ').trim()) + oldRecent).take(MAX_LINES)
                prefs.edit().putInt(KEY_COUNT, newCount).putString(KEY_RECENT, newRecent.joinToString("\n")).apply()
                Pair(newCount, newRecent)
            }

            val builder = NotificationCompat.Builder(ctx, DONE_CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_download)
                .setAutoCancel(true)
                // Only the first one makes a sound; later updates change the text quietly.
                .setOnlyAlertOnce(true)
                .setContentIntent(openAppIntent(ctx))
            if (count == 1) {
                builder.setContentTitle("Download complete").setContentText(recent.first())
            } else {
                val style = NotificationCompat.InboxStyle().setBigContentTitle("$count downloads complete")
                for (line in recent) style.addLine(line)
                if (count > recent.size) style.setSummaryText("+${count - recent.size} more")
                builder
                    .setContentTitle("$count downloads complete")
                    .setContentText(recent.first())
                    .setStyle(style)
                    .setNumber(count)
            }
            NotificationManagerCompat.from(ctx).notify(DONE_ID, builder.build())
        } catch (e: SecurityException) {
        }
    }

    /** The app was opened: the "completed" notification is seen, so remove it and start counting again. */
    fun clearDone(ctx: Context) {
        try {
            synchronized(doneLock) {
                ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().apply()
            }
            NotificationManagerCompat.from(ctx).cancel(DONE_ID)
        } catch (e: Exception) {
        }
    }
}
