package io.nexbyte.app

/** What [DownloadService.update] should do with one progress update. */
internal enum class ServiceAction {
    /** The service is really in the foreground: only refresh the notification. */
    UPDATE_NOTIFICATION,

    /** Ask the system to start (or re-start) the foreground service. */
    START,

    /** A start was asked for a moment ago and has not arrived yet: do not ask again. */
    WAIT,
}

/**
 * Pure decision (no Android classes) so it can be unit tested on the JVM.
 *
 * The old code trusted a single static "running" flag. It said "running" from the moment
 * onStartCommand ran, but nothing proved the service was still in the foreground (stopped by the
 * system, start refused, stop() racing an update), so updates only posted a plain notification and
 * the process could be killed mid-download.
 *
 * [foreground] must be true only between a successful startForeground() and onDestroy()/stop().
 * [startRequestedAtMs] is when startForegroundService() was last called (0 = none pending).
 * A start that has not arrived after [retryAfterMs] is treated as lost and asked for again.
 */
internal fun decideServiceAction(
    foreground: Boolean,
    startRequestedAtMs: Long,
    nowMs: Long,
    retryAfterMs: Long = 3_000L,
): ServiceAction = when {
    foreground -> ServiceAction.UPDATE_NOTIFICATION
    startRequestedAtMs > 0L && nowMs - startRequestedAtMs < retryAfterMs -> ServiceAction.WAIT
    else -> ServiceAction.START
}
