package io.nexbyte.app

/**
 * Pure file-name logic (no Android classes), so it can be unit tested on the JVM.
 */

/** "name.ext" -> "name (1).ext" -> "name (2).ext", the first one that is not in [taken] (lower case). */
internal fun uniqueFileName(name: String, taken: Set<String>): String {
    if (name.lowercase() !in taken) return name
    val dot = name.lastIndexOf('.')
    val hasExt = dot > 0 && name.length - dot <= 9
    val base = if (hasExt) name.substring(0, dot) else name
    val ext = if (hasExt) name.substring(dot) else ""
    var n = 1
    while (true) {
        val candidate = "$base ($n)$ext"
        if (candidate.lowercase() !in taken) return candidate
        n++
    }
}

/**
 * MediaStore keeps RELATIVE_PATH with a trailing slash ("Download/Nexbyte/") on most phones, but
 * not every maker / Android version does, and a query with the wrong form silently finds nothing
 * (then two files get the same name). Ask for both forms. Works whether or not [relative] already
 * ends with a slash.
 */
internal fun relativePathVariants(relative: String): List<String> {
    val bare = relative.trim().trimEnd('/')
    return listOf("$bare/", bare)
}

/**
 * Hands out names that are free right now AND not promised to another download that is still
 * being saved. Without it, two downloads of the same title that finish together both look at the
 * folder (which does not list the other one yet) and pick the same name.
 *
 * Use: [reserve] a name, save the file, then [release] it (in a finally block). Once released
 * the saved file itself is visible to the next lookup.
 */
internal class NameReservations {
    private val held = HashMap<String, MutableSet<String>>()

    /**
     * [dirKey] identifies the folder. [existing] lists the lower-case names already there; it is
     * called while holding the lock, so the lookup and the reservation cannot be interleaved.
     */
    fun reserve(dirKey: String, name: String, existing: () -> Set<String>): String = synchronized(this) {
        val mine = held.getOrPut(dirKey) { HashSet() }
        val chosen = uniqueFileName(name, existing() + mine)
        mine.add(chosen.lowercase())
        chosen
    }

    fun release(dirKey: String, name: String) {
        synchronized(this) {
            val mine = held[dirKey] ?: return
            mine.remove(name.lowercase())
            if (mine.isEmpty()) held.remove(dirKey)
        }
    }

    /** Names currently promised in [dirKey] (for tests). */
    fun heldIn(dirKey: String): Set<String> = synchronized(this) { held[dirKey]?.toSet() ?: emptySet() }
}
