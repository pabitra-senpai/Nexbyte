package io.nexbyte.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Receives the "Pause all" / "Cancel all" buttons of the progress notification. */
class NotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Notifier.ACTION_PAUSE_ALL -> EngineBridge.onNotificationAction(context.applicationContext, "pauseAll")
            Notifier.ACTION_CANCEL_ALL -> EngineBridge.onNotificationAction(context.applicationContext, "cancelAll")
        }
    }
}
