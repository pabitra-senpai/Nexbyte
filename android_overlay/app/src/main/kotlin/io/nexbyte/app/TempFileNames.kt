package io.nexbyte.app

/**
 * Names of the temporary files one download leaves behind. Pure logic (no Android classes).
 *
 * Two kinds exist, in two different folders:
 *  - yt-dlp:  "<taskId>.<anything>"  in cacheDir/dl   ("<id>.f137.mp4.part", "<id>.mp4.ytdl" ...)
 *  - images:  "<taskId>_<n>.part"    in cacheDir      (written by the Dart side, one per picture)
 */
internal object TempFileNames {

    /** A leftover of the yt-dlp run of [taskId]. */
    fun isYtDlpTemp(fileName: String, taskId: String): Boolean = fileName.startsWith("$taskId.")

    /** A partly downloaded picture of [taskId]: "<taskId>_<n>.part". */
    fun isImagePart(fileName: String, taskId: String): Boolean =
        Regex("^${Regex.escape(taskId)}_\\d+\\.part$").matches(fileName)

    /** Any leftover of [taskId], in either folder. */
    fun isTaskTemp(fileName: String, taskId: String): Boolean =
        isYtDlpTemp(fileName, taskId) || isImagePart(fileName, taskId)
}
