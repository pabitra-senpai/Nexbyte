package io.nexbyte.app

import android.content.Context
import android.net.Uri
import android.webkit.CookieManager

/**
 * The in-app browser's cookie jar is the one place logins live. Nothing is copied or stored by Nexbyte:
 * when a download starts, the cookies of the link's own site are read from the jar and given to yt-dlp
 * for that one run, so they are always the current ones. The cookies of other sites are never sent.
 *
 * Android cannot list what is in the jar, so the sites the person visited are noted here (a name and a
 * time, nothing else) to show them in Settings > Advanced > Logins.
 */
object BrowserCookies {
    private const val PREFS = "nexbyte_browser_sites"
    private const val PREFIX = "site."

    /** Sites whose login also needs the cookies of other sites (YouTube signs in through Google). */
    private val RELATED = mapOf(
        "youtube.com" to listOf("google.com"),
        "youtu.be" to listOf("youtube.com", "google.com"),
    )
    private val SECOND_LEVEL = setOf("co", "com", "org", "net", "gov", "edu", "ac")

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** "m.youtube.com" -> "youtube.com", "www.bbc.co.uk" -> "bbc.co.uk". */
    fun registrable(host: String): String {
        val parts = host.lowercase().trim('.').split('.')
        if (parts.size <= 2) return parts.joinToString(".")
        val last = parts.last()
        val second = parts[parts.size - 2]
        val keep = if (last.length == 2 && second in SECOND_LEVEL) 3 else 2
        return parts.takeLast(keep).joinToString(".")
    }

    fun hostOf(url: String): String? = try {
        Uri.parse(url).host?.lowercase()
    } catch (_: Throwable) {
        null
    }

    /** The site of [url] and the sites its login also needs. */
    private fun domainsFor(url: String): List<String> {
        val host = hostOf(url) ?: return emptyList()
        val own = registrable(host)
        return listOf(own) + (RELATED[own] ?: emptyList())
    }

    /** Addresses to ask the jar about: host-only cookies live on the exact host or on "www.". */
    private fun probeUrls(domain: String, host: String?): List<String> {
        val out = linkedSetOf<String>()
        if (host != null && registrable(host) == domain) out.add("https://$host")
        out.add("https://$domain")
        out.add("https://www.$domain")
        return out.toList()
    }

    private fun hasControl(s: String) = s.any { it == '\t' || it == '\n' || it == '\r' }

    /** Cookie lines (Netscape format, no header) for a download of [url]. Empty when the jar has none. */
    fun linesFor(url: String): List<String> {
        return try {
            val jar = CookieManager.getInstance()
            val host = hostOf(url)
            val expiry = System.currentTimeMillis() / 1000 + 7L * 24 * 3600
            val seen = linkedMapOf<String, String>()
            for (domain in domainsFor(url)) {
                for (probe in probeUrls(domain, host)) {
                    val raw = jar.getCookie(probe) ?: continue
                    for (pair in raw.split(";")) {
                        val eq = pair.indexOf('=')
                        if (eq <= 0) continue
                        val name = pair.substring(0, eq).trim()
                        val value = pair.substring(eq + 1).trim()
                        if (name.isEmpty() || hasControl(name) || hasControl(value)) continue
                        seen.putIfAbsent(
                            "$domain|$name",
                            listOf(".$domain", "TRUE", "/", "TRUE", expiry.toString(), name, value).joinToString("\t"),
                        )
                    }
                }
            }
            seen.values.toList()
        } catch (_: Throwable) {
            emptyList() // never block a download because of cookies
        }
    }

    /** Notes that the person visited a site that has cookies. */
    fun touch(ctx: Context, domain: String) {
        if (domain.isEmpty()) return
        prefs(ctx).edit().putLong(PREFIX + domain, System.currentTimeMillis()).apply()
    }

    private fun hasCookies(domain: String): Boolean = try {
        val jar = CookieManager.getInstance()
        probeUrls(domain, null).any { !jar.getCookie(it).isNullOrEmpty() }
    } catch (_: Throwable) {
        false
    }

    /** Sites visited that still have cookies, newest first: (domain, time). */
    fun sites(ctx: Context): List<Pair<String, Long>> =
        prefs(ctx).all.entries
            .filter { it.key.startsWith(PREFIX) && it.value is Long }
            .map { it.key.removePrefix(PREFIX) to (it.value as Long) }
            .filter { hasCookies(it.first) }
            .sortedByDescending { it.second }

    /** Expires every cookie of a site (and of the sites its login needs) and forgets the site. */
    fun signOut(ctx: Context, domain: String) {
        if (domain.isEmpty()) return
        val jar = CookieManager.getInstance()
        val domains = listOf(domain) + (RELATED[domain] ?: emptyList())
        val gone = "Expires=Thu, 01 Jan 1970 00:00:00 GMT; Max-Age=0; Path=/; Secure"
        for (d in domains) {
            for (probe in probeUrls(d, null)) {
                val raw = jar.getCookie(probe) ?: continue
                for (pair in raw.split(";")) {
                    val eq = pair.indexOf('=')
                    if (eq <= 0) continue
                    val name = pair.substring(0, eq).trim()
                    jar.setCookie(probe, "$name=; $gone; Domain=.$d")
                    jar.setCookie(probe, "$name=; $gone")
                }
            }
        }
        jar.flush()
        val edit = prefs(ctx).edit()
        domains.forEach { edit.remove(PREFIX + it) }
        edit.apply()
    }

    /** Clears the whole jar and the list of sites. */
    fun clearAll(ctx: Context) {
        val jar = CookieManager.getInstance()
        jar.removeAllCookies(null)
        jar.flush()
        prefs(ctx).edit().clear().apply()
    }
}
