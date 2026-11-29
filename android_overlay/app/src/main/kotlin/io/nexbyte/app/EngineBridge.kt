package io.nexbyte.app

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.StatFs
import android.provider.Settings
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicLong

/**
 * Bridge between Flutter and yt-dlp (youtubedl-android).
 * Channels:  "nexbyte/engine" (commands)  and  "nexbyte/progress" (events).
 */
object EngineBridge {
    private lateinit var appContext: Context
    private val main = Handler(Looper.getMainLooper())
    /** Short jobs (link lookups, saving files, engine update). Never used for downloads. */
    private val pool = Executors.newCachedThreadPool()

    /**
     * Downloads only. A download keeps its thread for its whole life, so they get their own
     * bounded pool: link lookups on [pool] are never starved by running downloads.
     * The size follows the "Max downloads" setting (see setMaxDownloads) plus [DOWNLOAD_SPARE]
     * threads, because a paused or canceled download needs a moment to let go of its thread.
     */
    private const val DOWNLOAD_SPARE = 2
    private val downloadPool = ThreadPoolExecutor(
        2 + DOWNLOAD_SPARE, 2 + DOWNLOAD_SPARE, 30L, TimeUnit.SECONDS, LinkedBlockingQueue<Runnable>(),
    ).apply { allowCoreThreadTimeOut(true) }

    /**
     * Last moment yt-dlp printed anything for a running download (every output line counts).
     * The watchdog fails a download that stays silent for [STALL_LIMIT_MS].
     */
    private val lastActivity = ConcurrentHashMap<String, Long>()
    private const val STALL_LIMIT_MS = 10 * 60 * 1000L
    private const val WATCHDOG_EVERY_MS = 30_000L
    private var watchdogOn = false

    /** Temp files of downloads that are not running and were not touched for this long are removed. */
    private const val STALE_TEMP_MS = 24 * 60 * 60 * 1000L
    private var sink: EventChannel.EventSink? = null
    private var initialized = false

    /** Link lookups share the engine; an engine update needs it alone. */
    private val engineLock = java.util.concurrent.locks.ReentrantReadWriteLock()

    /**
     * Latest run token per task id. A paused/canceled run loses its token, so its
     * thread stays silent even if the user resumes the same task right away
     * (the old thread must not report an error for the new run).
     */
    private val runs = ConcurrentHashMap<String, Long>()
    private val runCounter = AtomicLong(0)

    /** Android 7-9 only: callers waiting for the answer of the storage permission dialog. */
    private const val REQ_STORAGE = 1002
    private const val REQ_PICK_FOLDER = 1003
    private const val REQ_PICK_COOKIES = 1004
    private var pickWaiting: MethodChannel.Result? = null
    private var cookiesWaiting: MethodChannel.Result? = null
    private const val REQ_PICK_TEXT = 1005
    private const val REQ_LOGIN = 1006
    private var loginWaiting: MethodChannel.Result? = null
    private const val TEXT_MAX_BYTES = 5 * 1024 * 1024
    private var textWaiting: MethodChannel.Result? = null
    private val storageWaiters = mutableListOf<MethodChannel.Result>()
    private var storageAsking = false

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        appContext = activity.applicationContext
        Notifier.ensureChannels(appContext)
        // Opening the app counts as seeing the "completed" notification.
        Notifier.clearDone(appContext)

        MethodChannel(messenger, "nexbyte/engine").setMethodCallHandler { call, result ->
            try {
                handle(activity, call, result)
            } catch (e: Throwable) {
                result.error(ErrorClassifier.classify(e), e.message ?: e.javaClass.simpleName, null)
            }
        }
        EventChannel(messenger, "nexbyte/network").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                startNetworkWatch(events)
            }

            override fun onCancel(arguments: Any?) {
                stopNetworkWatch()
            }
        })
        EventChannel(messenger, "nexbyte/progress").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                sink = events
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        })
    }

    /** Stops every running download (partial files are kept, so "Resume" can continue them). */
    fun cancelAll() {
        val ids = runs.keys.toList()
        runs.clear()
        lastActivity.clear()
        for (id in ids) {
            try {
                YoutubeDL.getInstance().destroyProcessById(id)
            } catch (_: Throwable) {
            }
        }
    }

    /**
     * A button of the progress notification was tapped ([action]: "pauseAll" or "cancelAll").
     *
     * - App screen alive (Dart is listening): the action goes through the progress event channel
     *   and the app pauses/cancels its tasks, so the list on screen stays correct.
     * - App screen gone (swiped from recents, downloads still running): nothing in Dart can react,
     *   so the downloads are stopped here and the same action is handed to the app the next time
     *   it opens (see "takePendingAction").
     */
    fun onNotificationAction(ctx: Context, action: String) {
        if (!::appContext.isInitialized) appContext = ctx
        if (sink != null) {
            emit(mapOf("type" to "action", "action" to action))
            return
        }
        val ids = runs.keys.toList()
        cancelAll() // keeps partial files, so a paused download can continue later
        if (action == "cancelAll") pool.execute { ids.forEach { cleanTemp(it) } }
        val prefs = appContext.getSharedPreferences(PENDING_PREFS, Context.MODE_PRIVATE)
        // "cancel" wins over an earlier "pause" that the app has not picked up yet.
        val keepCancel = prefs.getString("action", null) == "cancelAll"
        val pendingIds = (prefs.getString("ids", "")?.split(',')?.filter { it.isNotEmpty() } ?: emptyList()) + ids
        prefs.edit()
            .putString("action", if (keepCancel) "cancelAll" else action)
            .putString("ids", pendingIds.distinct().joinToString(","))
            .apply()
        DownloadService.stop(appContext)
    }

    private const val PENDING_PREFS = "nexbyte_pending_action"

    /** The action a notification button asked for while the app screen was closed (and clears it). */
    private fun takePendingAction(): Map<String, Any?>? {
        val prefs = appContext.getSharedPreferences(PENDING_PREFS, Context.MODE_PRIVATE)
        val action = prefs.getString("action", null) ?: return null
        val ids = prefs.getString("ids", "")?.split(',')?.filter { it.isNotEmpty() } ?: emptyList()
        prefs.edit().clear().apply()
        return mapOf("action" to action, "ids" to ids)
    }

    // ---------------------------------------------------------------- helpers

    @Synchronized
    private fun ensureInit() {
        if (initialized) return
        YoutubeDL.getInstance().init(appContext)
        FFmpeg.getInstance().init(appContext)
        initialized = true
    }

    private fun emit(map: Map<String, Any?>) {
        main.post { sink?.success(map) }
    }

    /** Runs [block] on a worker thread and replies on the main thread. */
    private fun async(result: MethodChannel.Result, url: String? = null, block: () -> Any?) {
        pool.execute {
            try {
                val value = block()
                main.post { result.success(value) }
            } catch (e: Throwable) {
                // The code (see ErrorClassifier) is what Dart uses to pick the message.
                val code = ErrorClassifier.classify(e, url)
                main.post { result.error(code, e.message ?: e.javaClass.simpleName, null) }
            }
        }
    }

    // ---------------------------------------------------------------- cookies (optional, opt-in)

    private const val COOKIES_PREFS = "nexbyte_cookies"
    private const val COOKIES_MAX_BYTES = 2 * 1024 * 1024

    /** The imported cookies.txt. Lives in app-private storage; never shared, logged or uploaded. */
    private fun cookiesFile(): File = File(appContext.filesDir, "nexbyte_cookies.txt")

    private fun cookiesEnabled(): Boolean =
        appContext.getSharedPreferences(COOKIES_PREFS, Context.MODE_PRIVATE).getBoolean("enabled", false)

    private fun setCookiesEnabled(on: Boolean) {
        appContext.getSharedPreferences(COOKIES_PREFS, Context.MODE_PRIVATE).edit().putBoolean("enabled", on).apply()
    }

    /**
     * Adds `--cookies <copy>` when the person turned cookies on and imported a file.
     * yt-dlp writes the cookie jar back when it exits, so every run gets its own copy
     * (parallel runs never write to the same file). Returns the copy to delete afterwards, or null.
     */
    private fun attachCookies(request: YoutubeDLRequest, tag: String): File? {
        try {
            val src = cookiesFile()
            if (!cookiesEnabled() || !src.isFile || src.length() == 0L) return null
            val copy = File(tempDir(), "ck_$tag.txt")
            src.copyTo(copy, overwrite = true)
            request.addOption("--cookies", copy.absolutePath)
            return copy
        } catch (_: Throwable) {
            return null // never block a download because of cookies
        }
    }

    private fun dropCookiesCopy(copy: File?) {
        try {
            copy?.delete()
        } catch (_: Throwable) {
        }
    }

    /**
     * Reads a Netscape cookies.txt. Keeps only well-formed cookie lines (yt-dlp refuses a file with
     * a broken line) and returns the clean text plus {count, domains}. Throws when nothing is usable.
     */
    private fun parseCookies(text: String): Pair<String, Map<String, Any>> {
        val kept = StringBuilder("# Netscape HTTP Cookie File\n")
        var count = 0
        val domains = linkedSetOf<String>()
        for (raw in text.removePrefix("\uFEFF").lineSequence()) {
            val line = raw.trim()
            if (line.isEmpty()) continue
            // "#HttpOnly_" lines are real cookies; every other "#" line is a comment.
            val body = if (line.startsWith("#HttpOnly_")) line.removePrefix("#HttpOnly_") else line
            if (body.startsWith("#")) continue
            val parts = body.split('\t')
            if (parts.size < 7) continue
            if (parts[4].isNotEmpty() && parts[4].toLongOrNull() == null) continue
            kept.append(line).append('\n')
            count++
            domains.add(parts[0].trimStart('.').removePrefix("www."))
        }
        if (count == 0) throw IllegalArgumentException("Not a cookies.txt file (Netscape format)")
        return kept.toString() to mapOf("count" to count, "domains" to domains.take(8).toList(), "domainCount" to domains.size)
    }

    private fun cookiesStatus(): Map<String, Any?> {
        val f = cookiesFile()
        if (!f.isFile || f.length() == 0L) return mapOf("imported" to false)
        return try {
            val info = parseCookies(f.readText()).second
            info + mapOf("imported" to true, "savedAt" to f.lastModified())
        } catch (_: Throwable) {
            mapOf("imported" to false)
        }
    }

    private fun importCookies(uri: Uri): Map<String, Any?> {
        val bytes = appContext.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: throw IllegalStateException("Could not read the file")
        if (bytes.size > COOKIES_MAX_BYTES) throw IllegalArgumentException("File is too large for a cookies.txt")
        val (clean, info) = parseCookies(String(bytes, Charsets.UTF_8))
        val tmp = File(appContext.filesDir, "nexbyte_cookies.tmp")
        tmp.writeText(clean)
        if (!tmp.renameTo(cookiesFile())) {
            cookiesFile().writeText(clean)
            tmp.delete()
        }
        return info + mapOf("imported" to true, "savedAt" to cookiesFile().lastModified())
    }

    // ---------------------------------------------------------------- sign in inside the app

    private fun siteKey(id: String) = "site.$id"
    private fun siteDomainsKey(id: String) = "domains.$id"

    /** Cookie lines of the saved file (comments and the header dropped; "#HttpOnly_" lines kept). */
    private fun cookieBodyLines(): List<String> {
        val f = cookiesFile()
        if (!f.isFile) return emptyList()
        return f.readText().removePrefix("\uFEFF").lineSequence().map { it.trim() }
            .filter { it.isNotEmpty() && (!it.startsWith("#") || it.startsWith("#HttpOnly_")) }
            .toList()
    }

    private fun cookieLineDomain(line: String): String =
        line.removePrefix("#HttpOnly_").split('\t').firstOrNull().orEmpty().trimStart('.')

    private fun writeCookieLines(lines: List<String>) {
        val f = cookiesFile()
        if (lines.isEmpty()) {
            f.delete()
            return
        }
        val text = "# Netscape HTTP Cookie File\n" + lines.joinToString("\n") + "\n"
        val tmp = File(appContext.filesDir, "nexbyte_cookies.tmp")
        tmp.writeText(text)
        if (!tmp.renameTo(f)) {
            f.writeText(text)
            tmp.delete()
        }
    }

    /**
     * Keeps the cookies the in-app browser returned for a site. [json] is a list of
     * {domain, cookie} where cookie is the "a=b; c=d" text of the WebView cookie jar. The jar does not
     * report expiry dates, so they are saved for 180 days; a site that expires them sooner simply asks
     * for a new sign-in. Cookies of other sites already in the file are left alone.
     */
    private fun saveBrowserCookies(siteId: String, json: String): Map<String, Any?> {
        val arr = org.json.JSONArray(json)
        val expiry = System.currentTimeMillis() / 1000 + 180L * 24 * 3600
        val fresh = linkedMapOf<String, String>()
        val domains = linkedSetOf<String>()
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            val domain = o.optString("domain").trim().trimStart('.')
            if (domain.isEmpty() || domain.any { it.isWhitespace() }) continue
            for (pair in o.optString("cookie").split(";")) {
                val eq = pair.indexOf('=')
                if (eq <= 0) continue
                val name = pair.substring(0, eq).trim()
                val value = pair.substring(eq + 1).trim()
                if (name.isEmpty() || name.any { it == '\t' || it == '\n' || it == '\r' }) continue
                if (value.any { it == '\t' || it == '\n' || it == '\r' }) continue
                fresh["$domain|$name"] =
                    listOf(".$domain", "TRUE", "/", "TRUE", expiry.toString(), name, value).joinToString("\t")
            }
            domains.add(domain)
        }
        if (fresh.isEmpty()) throw IllegalArgumentException("No login was found. Sign in first, then tap Done")
        val kept = cookieBodyLines().filter { cookieLineDomain(it) !in domains }
        writeCookieLines(kept + fresh.values)
        appContext.getSharedPreferences(COOKIES_PREFS, Context.MODE_PRIVATE).edit()
            .putLong(siteKey(siteId), System.currentTimeMillis())
            .putStringSet(siteDomainsKey(siteId), domains)
            .apply()
        return cookiesStatus()
    }

    /** Sites signed in through the in-app browser: [{id, savedAt}]. */
    private fun signedInSites(): List<Map<String, Any?>> {
        if (!cookiesFile().isFile) return emptyList()
        val prefs = appContext.getSharedPreferences(COOKIES_PREFS, Context.MODE_PRIVATE)
        return prefs.all.entries
            .filter { it.key.startsWith("site.") && it.value is Long }
            .map { mapOf("id" to it.key.removePrefix("site."), "savedAt" to it.value) }
    }

    /** Deletes the saved cookies of one site and clears the browser's own cookie jar. */
    private fun signOutSite(id: String) {
        if (id.isEmpty()) return
        val prefs = appContext.getSharedPreferences(COOKIES_PREFS, Context.MODE_PRIVATE)
        val domains = prefs.getStringSet(siteDomainsKey(id), null) ?: emptySet()
        if (domains.isNotEmpty()) {
            writeCookieLines(cookieBodyLines().filter { cookieLineDomain(it) !in domains })
        }
        prefs.edit().remove(siteKey(id)).remove(siteDomainsKey(id)).apply()
        main.post {
            try {
                val jar = android.webkit.CookieManager.getInstance()
                jar.removeAllCookies(null)
                jar.flush()
            } catch (_: Throwable) {
            }
        }
    }

    private fun clearSignedSites() {
        val prefs = appContext.getSharedPreferences(COOKIES_PREFS, Context.MODE_PRIVATE)
        val edit = prefs.edit()
        prefs.all.keys.filter { it.startsWith("site.") || it.startsWith("domains.") }.forEach { edit.remove(it) }
        edit.apply()
    }

    /** "-f" "best" "--newline"  ->  addOption("-f","best") addOption("--newline") */
    private fun addOptions(request: YoutubeDLRequest, args: List<String>) {
        var i = 0
        while (i < args.size) {
            val token = args[i]
            val next = args.getOrNull(i + 1)
            if (token.startsWith("-") && next != null && !next.startsWith("-")) {
                request.addOption(token, next)
                i += 2
            } else {
                request.addOption(token)
                i += 1
            }
        }
    }

    /** One type for the whole share: the exact type if all agree, else only the main type (video, audio, image), else any type. */
    private fun commonMime(mimes: List<String>): String {
        val distinct = mimes.filter { it.isNotEmpty() }.distinct()
        if (distinct.size == 1) return distinct[0]
        val majors = distinct.map { it.substringBefore('/') }.distinct()
        return if (majors.size == 1) majors[0] + "/*" else "*/*"
    }

    private fun mimeFor(ext: String): String = when (ext.lowercase()) {
        "mp4", "m4v" -> "video/mp4"
        "mkv" -> "video/x-matroska"
        "webm" -> "video/webm"
        "mov" -> "video/quicktime"
        "mp3" -> "audio/mpeg"
        "m4a" -> "audio/mp4"
        "aac" -> "audio/aac"
        "opus" -> "audio/ogg"
        "ogg" -> "audio/ogg"
        "wav" -> "audio/wav"
        "flac" -> "audio/flac"
        "jpg", "jpeg" -> "image/jpeg"
        "png" -> "image/png"
        "webp" -> "image/webp"
        "srt" -> "application/x-subrip"
        "vtt" -> "text/vtt"
        else -> "application/octet-stream"
    }

    private fun tempDir(): File = File(appContext.cacheDir, "dl").apply { mkdirs() }

    /**
     * One JSON line per download that finished while the app side was not listening.
     * `drainCompleted()` hands them over and clears the file, so nothing is lost
     * when the process is killed right after the last file is saved.
     */
    private fun doneFile(): File = File(appContext.cacheDir, "nx_done.jsonl")

    private fun appendDoneRecord(record: Map<String, Any?>) {
        try {
            val o = org.json.JSONObject()
            for ((k, v) in record) if (v != null) o.put(k, v)
            doneFile().appendText(o.toString() + "\n")
        } catch (_: Throwable) {
        }
    }

    private fun readDoneRecords(): List<Map<String, Any?>> {
        val f = doneFile()
        if (!f.exists()) return emptyList()
        val out = mutableListOf<Map<String, Any?>>()
        try {
            for (line in f.readLines()) {
                val t = line.trim()
                if (t.isEmpty()) continue
                val o = org.json.JSONObject(t)
                val m = mutableMapOf<String, Any?>()
                for (k in o.keys()) m[k] = o.get(k)
                out.add(m)
            }
            f.delete()
        } catch (_: Throwable) {
        }
        return out
    }

    /** Every run is done: drop the foreground notification if the app side is not driving it. */
    private fun onRunsEmpty() {
        if (runs.isNotEmpty()) return
        if (pendingStop != null) return
        // Give the app a moment to start the next queued download before letting go.
        pendingStop = Runnable {
            pendingStop = null
            if (runs.isEmpty()) DownloadService.stop(appContext)
        }
        main.postDelayed(pendingStop!!, 1500)
    }

    private var pendingStop: Runnable? = null

    private fun cleanTemp(taskId: String) {
        tempDir().listFiles { f -> f.name.startsWith("$taskId.") }?.forEach { it.delete() }
    }

    /**
     * Removes leftovers of downloads that were killed with the process (.part / .ytdl / merge files).
     * A file is kept when its task is running now, when the app still lists the task
     * ([keepIds]: queued, paused or failed tasks can still be resumed), or when it is younger
     * than [STALE_TEMP_MS]. File names start with the task id: "<id>.f137.mp4.part", "<id>_0.part".
     */
    private fun cleanStaleTemp(keepIds: Set<String>) {
        val cutoff = System.currentTimeMillis() - STALE_TEMP_MS
        val protectedIds = keepIds + runs.keys
        fun stale(f: File, id: String) = f.isFile && id !in protectedIds && f.lastModified() < cutoff
        // yt-dlp downloads: <taskId>.<anything>
        tempDir().listFiles()?.forEach { f ->
            if (stale(f, f.name.substringBefore('.'))) f.delete()
        }
        // Images fetched by the app itself: <taskId>_<n>.part (in the cache folder)
        val imagePart = Regex("""^\d+_\d+\.part$""")
        appContext.cacheDir.listFiles()?.forEach { f ->
            if (imagePart.matches(f.name) && stale(f, f.name.substringBefore('_'))) f.delete()
        }
    }

    /** Keeps the download pool at [count] + [DOWNLOAD_SPARE] threads. Core never exceeds max. */
    private fun resizeDownloadPool(count: Int) {
        val size = count.coerceIn(1, 8) + DOWNLOAD_SPARE
        synchronized(downloadPool) {
            if (size > downloadPool.maximumPoolSize) {
                downloadPool.maximumPoolSize = size
                downloadPool.corePoolSize = size
            } else {
                downloadPool.corePoolSize = size
                downloadPool.maximumPoolSize = size
            }
        }
    }

    /** Main thread. Starts the stall check while downloads run; it stops itself when none do. */
    private fun startWatchdog() {
        if (watchdogOn) return
        watchdogOn = true
        main.postDelayed(watchdogTick, WATCHDOG_EVERY_MS)
    }

    private val watchdogTick = object : Runnable {
        override fun run() {
            val now = SystemClock.uptimeMillis() // does not count deep sleep, so a sleeping phone is not a stall
            var stopped = false
            for ((taskId, runId) in runs.toMap()) {
                val last = lastActivity[taskId] ?: continue // still waiting for a free thread
                if (now - last < STALL_LIMIT_MS) continue
                if (!runs.remove(taskId, runId)) continue
                lastActivity.remove(taskId)
                stopped = true
                // The thread of this run sees a stale token afterwards and stays silent.
                try {
                    YoutubeDL.getInstance().destroyProcessById(taskId)
                } catch (_: Throwable) {
                }
                emit(
                    mapOf(
                        "type" to "error",
                        "taskId" to taskId,
                        "code" to "timeout",
                        "message" to "No progress for ${STALL_LIMIT_MS / 60_000} minutes",
                    )
                )
            }
            if (runs.isEmpty()) {
                watchdogOn = false
                if (stopped) onRunsEmpty()
            } else {
                main.postDelayed(this, WATCHDOG_EVERY_MS)
            }
        }
    }

    private fun parseSpeed(line: String): String? =
        Regex("""at\s+([\d.]+\s?\w+/s)""").find(line)?.groupValues?.get(1)

    // ---------------------------------------------------------------- commands

    private fun handle(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "init" -> async(result) {
                ensureInit()
                YoutubeDL.getInstance().version(appContext) ?: "unknown"
            }

            "getInfo" -> {
                val url = call.argument<String>("url")!!
                val args = call.argument<List<String>>("args") ?: emptyList()
                // With an id the process can be stopped from Dart (cancelDownload) when it takes too long.
                val processId = call.argument<String>("processId")
                async(result, url) {
                    ensureInit()
                    val request = YoutubeDLRequest(url)
                    request.addOption("--dump-single-json")
                    request.addOption("--no-warnings")
                    // Fail fast instead of hanging on a bad connection.
                    request.addOption("--socket-timeout", "20")
                    request.addOption("--extractor-retries", "1")
                    addOptions(request, args)
                    val cookieCopy = attachCookies(request, processId ?: "info_${System.nanoTime()}")
                    engineLock.readLock().lock()
                    try {
                        val response = if (processId != null) {
                            YoutubeDL.getInstance().execute(request, processId) { _, _, _ -> }
                        } else {
                            YoutubeDL.getInstance().execute(request)
                        }
                        response.out
                    } finally {
                        engineLock.readLock().unlock()
                        dropCookiesCopy(cookieCopy)
                    }
                }
            }

            "startDownload" -> {
                startDownload(
                    taskId = call.argument<String>("taskId")!!,
                    url = call.argument<String>("url")!!,
                    args = call.argument<List<String>>("args") ?: emptyList(),
                    displayBase = call.argument<String>("displayBase") ?: "nexbyte",
                    title = call.argument<String>("title") ?: "Nexbyte",
                    kind = call.argument<String>("kind") ?: "video",
                    thumbnailUrl = call.argument<String>("thumbnailUrl"),
                    platformName = call.argument<String>("platformName") ?: "",
                    treeUri = call.argument<String>("treeUri"),
                )
                result.success(null)
            }

            "runningTaskIds" -> result.success(runs.keys.toList())

            "takePendingAction" -> result.success(takePendingAction())

            "setMaxDownloads" -> {
                resizeDownloadPool(call.argument<Int>("count") ?: 2)
                result.success(null)
            }

            "cleanStaleTemp" -> {
                val keep = call.argument<List<String>>("keepTaskIds")?.toSet() ?: emptySet()
                async(result) {
                    cleanStaleTemp(keep)
                    null
                }
            }

            "drainCompleted" -> async(result) { readDoneRecords() }

            "cancelDownload" -> {
                val taskId = call.argument<String>("taskId")!!
                val deleteTemp = call.argument<Boolean>("deleteTemp") ?: false
                runs.remove(taskId) // invalidates the running thread
                lastActivity.remove(taskId)
                // Destroy the process right away: doing it later on the pool could kill
                // a new run that was started with the same task id after "Resume".
                try {
                    YoutubeDL.getInstance().destroyProcessById(taskId)
                } catch (_: Throwable) {
                }
                if (deleteTemp) pool.execute { cleanTemp(taskId) }
                result.success(null)
            }

            "updateEngine" -> async(result) {
                ensureInit()
                engineLock.writeLock().lock()
                try {
                    val status = YoutubeDL.getInstance().updateYoutubeDL(appContext, YoutubeDL.UpdateChannel.STABLE)
                    mapOf(
                        "status" to (status?.toString() ?: "UNKNOWN"),
                        "version" to (YoutubeDL.getInstance().version(appContext) ?: ""),
                    )
                } finally {
                    engineLock.writeLock().unlock()
                }
            }

            "saveToPublic" -> {
                val temp = call.argument<String>("tempPath")!!
                val name = call.argument<String>("name")!!
                val mime = call.argument<String>("mime") ?: "application/octet-stream"
                val treeUri = call.argument<String>("treeUri")
                async(result) { MediaStoreSaver.save(appContext, File(temp), name, mime, treeUri) }
            }

            "pickFolder" -> {
                if (pickWaiting != null) {
                    result.error("BUSY", "The folder picker is already open", null)
                } else {
                    pickWaiting = result
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                        )
                        activity.startActivityForResult(intent, REQ_PICK_FOLDER)
                    } catch (e: Exception) {
                        pickWaiting = null
                        result.error("NO_APP", "No file manager can pick a folder", null)
                    }
                }
            }

            "cookiesStatus" -> async(result) { cookiesStatus() }

            // The in-app browser (LoginBrowserActivity). The answer comes in onActivityResult.
            "openLoginBrowser" -> {
                if (loginWaiting != null) {
                    result.error("BUSY", "The browser is already open", null)
                } else {
                    loginWaiting = result
                    try {
                        val intent = Intent(activity, LoginBrowserActivity::class.java)
                            .putExtra(LoginBrowserActivity.EXTRA_SITE_ID, call.argument<String>("siteId"))
                            .putExtra(LoginBrowserActivity.EXTRA_SITE_NAME, call.argument<String>("siteName"))
                            .putExtra(LoginBrowserActivity.EXTRA_URL, call.argument<String>("url"))
                            .putStringArrayListExtra(
                                LoginBrowserActivity.EXTRA_COOKIE_URLS,
                                ArrayList(call.argument<List<String>>("cookieUrls") ?: emptyList()),
                            )
                        activity.startActivityForResult(intent, REQ_LOGIN)
                    } catch (e: Exception) {
                        loginWaiting = null
                        result.error("NO_APP", "The in-app browser could not be opened", null)
                    }
                }
            }

            "signedInSites" -> async(result) { signedInSites() }

            "signOutSite" -> async(result) {
                signOutSite(call.argument<String>("id") ?: "")
                null
            }

            "setCookiesEnabled" -> {
                setCookiesEnabled(call.argument<Boolean>("enabled") ?: false)
                result.success(null)
            }

            "removeCookies" -> async(result) {
                try {
                    cookiesFile().delete()
                    clearSignedSites()
                    tempDir().listFiles { f -> f.name.startsWith("ck_") }?.forEach { it.delete() }
                } catch (_: Throwable) {
                }
                null
            }

            "pickCookies" -> {
                if (cookiesWaiting != null) {
                    result.error("BUSY", "The file picker is already open", null)
                } else {
                    cookiesWaiting = result
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        activity.startActivityForResult(intent, REQ_PICK_COOKIES)
                    } catch (e: Exception) {
                        cookiesWaiting = null
                        result.error("NO_APP", "No file manager can pick a file", null)
                    }
                }
            }

            // Opens the file picker and returns the text of the chosen file (a Nexbyte backup).
            "pickTextFile" -> {
                if (textWaiting != null) {
                    result.error("BUSY", "The file picker is already open", null)
                } else {
                    textWaiting = result
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        activity.startActivityForResult(intent, REQ_PICK_TEXT)
                    } catch (e: Exception) {
                        textWaiting = null
                        result.error("NO_APP", "No file manager can pick a file", null)
                    }
                }
            }

            "releaseFolder" -> {
                val uri = call.argument<String>("uri")
                try {
                    if (uri != null) {
                        appContext.contentResolver.releasePersistableUriPermission(
                            Uri.parse(uri),
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                        )
                    }
                } catch (_: Exception) {
                }
                result.success(null)
            }

            "openFile" -> {
                val uri = Uri.parse(call.argument<String>("uri")!!)
                val mime = call.argument<String>("mime") ?: "*/*"
                try {
                    val view = Intent(Intent.ACTION_VIEW)
                        .setDataAndType(uri, mime)
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    activity.startActivity(Intent.createChooser(view, "Open with"))
                    result.success(null)
                } catch (e: Exception) {
                    result.error("NO_APP", "No app can open this file", null)
                }
            }

            "shareFile" -> {
                val uri = Uri.parse(call.argument<String>("uri")!!)
                val mime = call.argument<String>("mime") ?: "*/*"
                try {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType(mime)
                        .putExtra(Intent.EXTRA_STREAM, uri)
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    activity.startActivity(Intent.createChooser(send, "Share"))
                    result.success(null)
                } catch (e: Exception) {
                    result.error("SHARE", "Could not share this file", null)
                }
            }

            "shareFiles" -> {
                val uris = ArrayList<Uri>((call.argument<List<String>>("uris") ?: emptyList()).map { Uri.parse(it) })
                val mimes = call.argument<List<String>>("mimes") ?: emptyList()
                if (uris.isEmpty()) {
                    result.success(null)
                } else {
                    try {
                        val send = Intent(Intent.ACTION_SEND_MULTIPLE)
                            .setType(commonMime(mimes))
                            .putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        // The clip carries the read permission for every file.
                        val clip = ClipData.newRawUri("", uris[0])
                        for (u in uris.drop(1)) clip.addItem(ClipData.Item(u))
                        send.clipData = clip
                        activity.startActivity(Intent.createChooser(send, "Share"))
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("SHARE", "Could not share these files", null)
                    }
                }
            }

            "deleteFile" -> {
                val uri = call.argument<String>("uri") ?: ""
                val path = call.argument<String>("path") ?: ""
                async(result) { MediaStoreSaver.delete(appContext, uri, path) }
            }

            "fileExists" -> {
                val uri = call.argument<String>("uri") ?: ""
                val path = call.argument<String>("path") ?: ""
                async(result) { MediaStoreSaver.exists(appContext, uri, path) }
            }

            "isWifi" -> {
                val cm = appContext.getSystemService(ConnectivityManager::class.java)
                val caps = cm?.getNetworkCapabilities(cm.activeNetwork)
                result.success(
                    caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true ||
                        caps?.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) == true
                )
            }

            "networkState" -> {
                val cm = appContext.getSystemService(ConnectivityManager::class.java)
                result.success(networkMap(cm?.getNetworkCapabilities(cm.activeNetwork)))
            }

            "freeBytes" -> {
                @Suppress("DEPRECATION")
                val dir = Environment.getExternalStorageDirectory() ?: appContext.cacheDir
                result.success(StatFs(dir.path).availableBytes)
            }

            "cacheDir" -> result.success(appContext.cacheDir.absolutePath)

            "updateService" -> {
                DownloadService.update(
                    appContext,
                    call.argument<Int>("count") ?: 1,
                    call.argument<Int>("percent") ?: 0,
                    call.argument<String>("text") ?: "Downloading",
                )
                result.success(null)
            }

            "stopService" -> {
                DownloadService.stop(appContext)
                result.success(null)
            }

            "installApk" -> {
                try {
                    ApkInstaller.install(activity, call.argument<String>("path")!!)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("INSTALL", e.message ?: "Could not open the installer", null)
                }
            }

            "canInstallApks" -> {
                result.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                        appContext.packageManager.canRequestPackageInstalls()
                )
            }

            "openInstallSettings" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:${appContext.packageName}"),
                    )
                    activity.startActivity(intent)
                }
                result.success(null)
            }

            "appVersion" -> {
                @Suppress("DEPRECATION")
                val info = appContext.packageManager.getPackageInfo(appContext.packageName, 0)
                result.success(info.versionName)
            }

            "supportedAbis" -> result.success(Build.SUPPORTED_ABIS.toList())

            "openUrl" -> {
                try {
                    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url")!!))
                    activity.startActivity(intent)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("OPEN_URL", "Could not open the link", null)
                }
            }

            "setKeepScreenOn" -> {
                val on = call.argument<Boolean>("on") == true
                activity.runOnUiThread {
                    if (on) {
                        activity.window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        activity.window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }
                result.success(null)
            }

            "ensureStoragePermission" -> ensureStoragePermission(activity, result)

            "requestNotificationPermission" -> {
                if (Build.VERSION.SDK_INT >= 33 &&
                    activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                ) {
                    activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
                }
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    // ---------------------------------------------------------------- network watch

    private var netSink: EventChannel.EventSink? = null
    private var netCallback: ConnectivityManager.NetworkCallback? = null
    private var lastNet: Map<String, Any?>? = null

    /**
     * online = Android has verified that this network really reaches the internet
     * (a Wi-Fi without internet is not online). wifi = Wi-Fi or Ethernet.
     */
    private fun networkMap(caps: NetworkCapabilities?): Map<String, Any?> = mapOf(
        "online" to (caps != null &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)),
        "wifi" to (caps != null &&
            (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET))),
    )

    /** Only real changes are sent (capabilities also change for things like signal strength). */
    @Synchronized
    private fun pushNetwork(state: Map<String, Any?>) {
        if (state == lastNet) return
        lastNet = state
        main.post { netSink?.success(state) }
    }

    @Synchronized
    private fun startNetworkWatch(events: EventChannel.EventSink?) {
        stopNetworkWatch()
        netSink = events
        lastNet = null
        val cm = appContext.getSystemService(ConnectivityManager::class.java) ?: return
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                pushNetwork(networkMap(caps))
            }

            override fun onLost(network: Network) {
                pushNetwork(networkMap(null))
            }
        }
        try {
            // Reports the current network right away, then every change.
            cm.registerDefaultNetworkCallback(callback)
            netCallback = callback
        } catch (_: Throwable) {
        }
    }

    @Synchronized
    private fun stopNetworkWatch() {
        val callback = netCallback
        netCallback = null
        netSink = null
        if (callback != null) {
            try {
                appContext.getSystemService(ConnectivityManager::class.java)?.unregisterNetworkCallback(callback)
            } catch (_: Throwable) {
            }
        }
    }

    // ------------------------------------------------- storage permission (Android 7-9)

    /**
     * Android 10+ saves through MediaStore and needs no permission. On Android 7-9 (API 24-28)
     * the file is written straight into Download/Nexbyte, which needs WRITE_EXTERNAL_STORAGE
     * at runtime. Answers true when it is (or just became) granted.
     */
    private fun ensureStoragePermission(activity: Activity, result: MethodChannel.Result) {
        if (hasStoragePermission(activity)) {
            result.success(true)
            return
        }
        storageWaiters.add(result)
        if (storageAsking) return // a dialog is already open; this call just waits for it
        storageAsking = true
        try {
            val permission = Manifest.permission.WRITE_EXTERNAL_STORAGE
            val prefs = activity.getSharedPreferences("nexbyte_native", Context.MODE_PRIVATE)
            // Asked before and Android no longer shows its dialog = "Don't ask again" (or revoked in Settings).
            val blocked = prefs.getBoolean("storage_asked", false) &&
                !activity.shouldShowRequestPermissionRationale(permission)
            val builder = AlertDialog.Builder(activity, android.R.style.Theme_DeviceDefault_Dialog_Alert)
                .setTitle("Allow storage access")
                .setCancelable(false)
            if (blocked) {
                builder
                    .setMessage("Storage access is turned off for Nexbyte. Turn on Storage in the app settings so downloads can be saved to Download/Nexbyte.")
                    .setPositiveButton("Open settings") { _, _ ->
                        try {
                            activity.startActivity(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                    .setData(Uri.parse("package:${activity.packageName}"))
                            )
                        } catch (_: Exception) {
                        }
                        finishStoragePrompt(false)
                    }
                    .setNegativeButton("Not now") { _, _ -> finishStoragePrompt(false) }
            } else {
                builder
                    .setMessage("Nexbyte needs storage access on this Android version to save your downloads in the Download/Nexbyte folder.")
                    .setPositiveButton("Continue") { _, _ ->
                        prefs.edit().putBoolean("storage_asked", true).apply()
                        activity.requestPermissions(arrayOf(permission), REQ_STORAGE)
                    }
                    .setNegativeButton("Not now") { _, _ -> finishStoragePrompt(false) }
            }
            builder.show()
        } catch (e: Throwable) {
            finishStoragePrompt(false)
        }
    }

    private fun hasStoragePermission(ctx: Context): Boolean =
        Build.VERSION.SDK_INT > Build.VERSION_CODES.P ||
            ctx.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED

    /** Called from MainActivity.onActivityResult: the answer of the system folder picker. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_PICK_TEXT) {
            val waiting = textWaiting ?: return
            textWaiting = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                waiting.success(null) // cancelled
                return
            }
            pool.execute {
                try {
                    val bytes = appContext.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                        ?: throw IllegalStateException("Could not read the file")
                    if (bytes.size > TEXT_MAX_BYTES) throw IllegalArgumentException("This file is too large to be a Nexbyte backup")
                    val text = String(bytes, Charsets.UTF_8)
                    main.post { waiting.success(text) }
                } catch (e: Throwable) {
                    main.post { waiting.error("FILE", e.message ?: "This file cannot be read", null) }
                }
            }
            return
        }
        if (requestCode == REQ_LOGIN) {
            val waiting = loginWaiting ?: return
            loginWaiting = null
            val site = data?.getStringExtra(LoginBrowserActivity.EXTRA_SITE_ID)
            val json = data?.getStringExtra(LoginBrowserActivity.EXTRA_COOKIES)
            if (resultCode != Activity.RESULT_OK || site.isNullOrEmpty() || json.isNullOrEmpty()) {
                waiting.success(null) // closed without signing in
                return
            }
            pool.execute {
                try {
                    val info = saveBrowserCookies(site, json)
                    main.post { waiting.success(info) }
                } catch (e: Throwable) {
                    main.post { waiting.error("COOKIES", e.message ?: "The login could not be saved", null) }
                }
            }
            return
        }
        if (requestCode == REQ_PICK_COOKIES) {
            val waiting = cookiesWaiting ?: return
            cookiesWaiting = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                waiting.success(null) // cancelled
                return
            }
            pool.execute {
                try {
                    val info = importCookies(uri)
                    main.post { waiting.success(info) }
                } catch (e: Throwable) {
                    main.post { waiting.error("COOKIES", e.message ?: "This file cannot be used", null) }
                }
            }
            return
        }
        if (requestCode != REQ_PICK_FOLDER) return
        val waiting = pickWaiting ?: return
        pickWaiting = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            waiting.success(null) // cancelled
            return
        }
        try {
            // Keeps the access after the app is closed or the phone restarts.
            appContext.contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
            )
            waiting.success(mapOf("uri" to uri.toString(), "name" to MediaStoreSaver.folderName(appContext, uri.toString())))
        } catch (e: Exception) {
            waiting.error("FOLDER", e.message ?: "This folder cannot be used", null)
        }
    }

    /** Called from MainActivity.onRequestPermissionsResult. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQ_STORAGE) return
        finishStoragePrompt(grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
    }

    private fun finishStoragePrompt(granted: Boolean) {
        storageAsking = false
        val waiting = storageWaiters.toList()
        storageWaiters.clear()
        for (r in waiting) r.success(granted)
    }

    // ---------------------------------------------------------------- download

    private fun startDownload(
        taskId: String,
        url: String,
        args: List<String>,
        displayBase: String,
        title: String,
        kind: String,
        thumbnailUrl: String?,
        platformName: String,
        treeUri: String?,
    ) {
        val runId = runCounter.incrementAndGet()
        runs[taskId] = runId
        fun stale() = runs[taskId] != runId // paused, canceled or replaced by a newer run
        startWatchdog()
        downloadPool.execute {
            var cookieCopy: File? = null
            try {
                // Counted from the moment a thread is really free, not while the run waits for one.
                if (!stale()) lastActivity[taskId] = SystemClock.uptimeMillis()
                ensureInit()
                val dir = tempDir()
                val request = YoutubeDLRequest(url)
                // A stalled connection fails after 30 s (and yt-dlp retries) instead of hanging.
                request.addOption("--socket-timeout", "30")
                addOptions(request, args)
                cookieCopy = attachCookies(request, taskId)
                request.addOption("-o", File(dir, "$taskId.%(ext)s").absolutePath)

                var lastPercent = -1
                YoutubeDL.getInstance().execute(request, taskId) { progress, eta, line ->
                    if (stale()) return@execute
                    lastActivity[taskId] = SystemClock.uptimeMillis()
                    when {
                        line.contains("[Merger]") ->
                            emit(mapOf("type" to "status", "taskId" to taskId, "message" to "Merging…"))
                        line.contains("[ExtractAudio]") || line.contains("[VideoConvertor]") ->
                            emit(mapOf("type" to "status", "taskId" to taskId, "message" to "Converting…"))
                    }
                    val percent = progress.toInt()
                    if (percent >= 0 && percent != lastPercent) {
                        lastPercent = percent
                        emit(
                            mapOf(
                                "type" to "progress",
                                "taskId" to taskId,
                                "progress" to percent,
                                "eta" to eta,
                                "speed" to parseSpeed(line),
                            )
                        )
                    }
                }

                if (stale()) return@execute

                // "Subtitles only" has no video file: the result is the caption file (.srt, else .vtt).
                val subsOnly = args.contains("--skip-download")
                val output = if (subsOnly) {
                    dir.listFiles { f -> f.name.startsWith("$taskId.") && (f.name.endsWith(".srt") || f.name.endsWith(".vtt")) }
                        ?.minWithOrNull(compareBy<File>({ !it.name.endsWith(".srt") }, { it.name }))
                        ?: throw IllegalStateException("No subtitles found for the chosen languages")
                } else {
                    dir.listFiles { f ->
                        f.name.startsWith("$taskId.") &&
                            !f.name.endsWith(".part") && !f.name.endsWith(".ytdl") && !f.name.endsWith(".temp")
                    }?.maxByOrNull { it.length() } ?: throw IllegalStateException("No output file was created")
                }

                val ext = output.extension.lowercase()
                val mime = mimeFor(ext)
                // A caption file is named "<name>.<language>.srt", e.g. "My video.en.srt".
                val lang = output.name.removePrefix("$taskId.").removeSuffix(".$ext")
                val saveName = if (subsOnly && lang.isNotEmpty()) "$displayBase.$lang.$ext" else "$displayBase.$ext"
                val saved = MediaStoreSaver.save(appContext, output, saveName, mime, treeUri)
                cleanTemp(taskId)
                if (stale()) return@execute
                runs.remove(taskId, runId)
                lastActivity.remove(taskId)
                Notifier.done(appContext, title)
                val record = saved + mapOf(
                    "type" to "done",
                    "taskId" to taskId,
                    "title" to title,
                    "kind" to kind,
                    "thumbnailUrl" to thumbnailUrl,
                    "platformName" to platformName,
                )
                // Always written: if the app is listening it clears the record on the
                // next launch instead of adding it twice (the library keys on the uri).
                appendDoneRecord(record)
                emit(record)
                onRunsEmpty()
            } catch (e: Throwable) {
                if (stale()) return@execute // paused or canceled by the user
                runs.remove(taskId, runId)
                lastActivity.remove(taskId)
                emit(
                    mapOf(
                        "type" to "error",
                        "taskId" to taskId,
                        "code" to ErrorClassifier.classify(e, url),
                        "message" to (e.message ?: e.javaClass.simpleName),
                    )
                )
                onRunsEmpty()
            } finally {
                dropCookiesCopy(cookieCopy)
            }
        }
    }
}
