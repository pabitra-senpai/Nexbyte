package io.nexbyte.app

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TempFileNamesTest {
    private val id = "1764500000123456"

    @Test
    fun ytDlpLeftoversMatch() {
        assertTrue(TempFileNames.isYtDlpTemp("$id.f137.mp4.part", id))
        assertTrue(TempFileNames.isYtDlpTemp("$id.mp4.ytdl", id))
        assertTrue(TempFileNames.isYtDlpTemp("$id.en.srt", id))
    }

    @Test
    fun imagePartialsMatch() {
        assertTrue(TempFileNames.isImagePart("${id}_0.part", id))
        assertTrue(TempFileNames.isImagePart("${id}_17.part", id))
    }

    @Test
    fun theOldPatternDidNotCoverImagePartials() {
        // This is what cleanTemp() used to look for; it never matched an image partial.
        assertFalse(TempFileNames.isYtDlpTemp("${id}_0.part", id))
        assertTrue(TempFileNames.isTaskTemp("${id}_0.part", id))
    }

    @Test
    fun otherTasksAreNeverTouched() {
        val other = "17645000001234567" // starts with the same digits
        assertFalse(TempFileNames.isTaskTemp("$other.mp4.part", id))
        assertFalse(TempFileNames.isTaskTemp("${other}_0.part", id))
        assertFalse(TempFileNames.isTaskTemp("nx_done.jsonl", id))
    }

    @Test
    fun onlyDigitsAndPartCountAsAnImagePartial() {
        assertFalse(TempFileNames.isImagePart("${id}_x.part", id))
        assertFalse(TempFileNames.isImagePart("${id}_0.png", id))
        assertFalse(TempFileNames.isImagePart("${id}_.part", id))
    }

    @Test
    fun taskIdIsTakenLiterally() {
        // A dot in an id must not act as "any character".
        assertFalse(TempFileNames.isImagePart("1a2_0.part", "1.2"))
    }
}
