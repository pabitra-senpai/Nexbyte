package io.nexbyte.app

import android.system.ErrnoException
import android.system.OsConstants
import java.net.ConnectException
import java.net.SocketException
import java.net.SocketTimeoutException
import java.net.UnknownHostException

/**
 * Turns a failure into a short, stable code that the Dart side maps to a message
 * (lib/data/engine/engine_errors.dart). The codes are the contract:
 *
 *   ig_private, ig_login, fb_login, private, login_required, password, geo_blocked, unsupported,
 *   no_space, network, live, no_subtitles, unknown
 *
 * Java exception types and OS error numbers are used first (they never change).
 * yt-dlp only reports site problems as text, so those words live in this one place:
 * if yt-dlp changes a sentence, only this file needs a new keyword.
 */
object ErrorClassifier {

    fun classify(e: Throwable, url: String? = null): String {
        val chain = generateSequence(e) { it.cause }.take(8).toList()
        val text = chain.mapNotNull { it.message }.joinToString(" ").lowercase()
        fun has(vararg keys: String) = keys.any { text.contains(it) }

        if (has("no subtitles found")) return "no_subtitles"

        val instagram = text.contains("instagram") || url?.lowercase()?.contains("instagram.") == true

        if (instagram && has("private", "only available for registered users", "follow this account")) return "ig_private"
        if (instagram && has(
                "rate-limit", "rate limit", "too many requests", "429",
                "login required", "restricted video", "locked behind the login",
            )
        ) return "ig_login"

        val facebook = text.contains("facebook") || url?.lowercase()?.let { it.contains("facebook.") || it.contains("fb.watch") } == true
        if (facebook && has(
                "only available for registered users", "you must log in", "log in to continue",
                "login required", "use --cookies", "use cookies",
            )
        ) return "fb_login"

        // Vimeo: "This video is protected by a password, use the --video-password option".
        if (has("protected by a password", "video-password", "requires a password", "password-protected")) return "password"

        if (has(
                "private video", "video is private", "video unavailable", "has been removed",
                "this video is not available", "does not exist",
            )
        ) return "private"
        if (has("sign in", "log in", "login required", "age-restricted", "confirm your age", "cookies")) return "login_required"
        if (has("not available in your country", "blocked it in your country", "geo restrict", "geo-restrict")) return "geo_blocked"
        if (has("unsupported url")) return "unsupported"

        if (chain.any { it is ErrnoException && it.errno == OsConstants.ENOSPC } || has("no space", "enospc")) return "no_space"

        if (chain.any {
                it is UnknownHostException || it is ConnectException ||
                    it is SocketTimeoutException || it is SocketException
            } || has(
                "unable to resolve host", "unknownhost", "network is unreachable", "timed out",
                "connection reset", "failed to connect", "socketexception",
            )
        ) return "network"

        if (has("live stream", "is_live", "livestream")) return "live"
        return "unknown"
    }
}
