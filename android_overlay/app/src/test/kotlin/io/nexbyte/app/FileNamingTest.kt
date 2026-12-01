package io.nexbyte.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class FileNamingTest {

    @Test
    fun freeNameIsKept() {
        assertEquals("a.mp4", uniqueFileName("a.mp4", emptySet()))
        assertEquals("a.mp4", uniqueFileName("a.mp4", setOf("b.mp4")))
    }

    @Test
    fun takenNameGetsANumberBeforeTheExtension() {
        assertEquals("a (1).mp4", uniqueFileName("a.mp4", setOf("a.mp4")))
        assertEquals("a (2).mp4", uniqueFileName("a.mp4", setOf("a.mp4", "a (1).mp4")))
    }

    @Test
    fun comparisonIgnoresCase() {
        assertEquals("Song (1).MP3", uniqueFileName("Song.MP3", setOf("song.mp3")))
    }

    @Test
    fun nameWithoutExtensionOrWithHiddenDot() {
        assertEquals("notes (1)", uniqueFileName("notes", setOf("notes")))
        assertEquals(".hidden (1)", uniqueFileName(".hidden", setOf(".hidden")))
    }

    @Test
    fun relativePathVariantsCoverBothForms() {
        assertEquals(listOf("Download/Nexbyte/", "Download/Nexbyte"), relativePathVariants("Download/Nexbyte"))
        assertEquals(listOf("Download/Nexbyte/", "Download/Nexbyte"), relativePathVariants("Download/Nexbyte/"))
        assertEquals(listOf("Download/Nexbyte/", "Download/Nexbyte"), relativePathVariants(" Download/Nexbyte// "))
    }

    @Test
    fun reservationKeepsTwoSimultaneousSavesApart() {
        val r = NameReservations()
        // The folder does not list a file that is still being written.
        val first = r.reserve("dir", "clip.mp4") { emptySet() }
        val second = r.reserve("dir", "clip.mp4") { emptySet() }
        assertEquals("clip.mp4", first)
        assertEquals("clip (1).mp4", second)
    }

    @Test
    fun releasedNameIsFoundInTheFolderInstead() {
        val r = NameReservations()
        val first = r.reserve("dir", "clip.mp4") { emptySet() }
        r.release("dir", first)
        assertTrue(r.heldIn("dir").isEmpty())
        // After release the saved file is in the folder listing.
        assertEquals("clip (1).mp4", r.reserve("dir", "clip.mp4") { setOf("clip.mp4") })
    }

    @Test
    fun differentFoldersDoNotInterfere() {
        val r = NameReservations()
        assertEquals("x.mp4", r.reserve("a", "x.mp4") { emptySet() })
        assertEquals("x.mp4", r.reserve("b", "x.mp4") { emptySet() })
    }

    @Test
    fun manyThreadsAllGetDifferentNames() {
        val r = NameReservations()
        val n = 32
        val pool = Executors.newFixedThreadPool(8)
        val start = CountDownLatch(1)
        val names = java.util.Collections.synchronizedList(mutableListOf<String>())
        val done = CountDownLatch(n)
        repeat(n) {
            pool.execute {
                start.await()
                names.add(r.reserve("dir", "same.mp4") { emptySet() })
                done.countDown()
            }
        }
        start.countDown()
        assertTrue(done.await(10, TimeUnit.SECONDS))
        pool.shutdown()
        assertEquals(n, names.map { it.lowercase() }.toSet().size)
    }
}
