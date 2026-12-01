package io.nexbyte.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ImageSamplingTest {

    @Test
    fun smallPictureIsNotSubsampled() {
        assertEquals(1, sampleSizeFor(200, 150, 256))
        assertEquals(1, sampleSizeFor(256, 256, 256))
    }

    @Test
    fun largePictureIsSubsampledButStaysAtLeastTargetSize() {
        assertEquals(1, sampleSizeFor(500, 400, 256)) // 250 < 256 after halving
        assertEquals(4, sampleSizeFor(1080, 1350, 256)) // 1350 / 4 = 337 >= 256, 1350 / 8 = 168 < 256
        assertEquals(8, sampleSizeFor(4000, 3000, 256)) // 4000 / 8 = 500 >= 256, 4000 / 16 = 250 < 256
    }

    @Test
    fun powerOfTwoAndNeverBelowTarget() {
        for ((w, h) in listOf(1080 to 1350, 4000 to 3000, 12000 to 800, 300 to 5000)) {
            val s = sampleSizeFor(w, h, 256)
            assertEquals("power of two for ${w}x$h", 0, s and (s - 1))
            val longSide = maxOf(w, h)
            assertTrue("${w}x$h sampled too far: $s", longSide / s >= 256 || s == 1)
            assertTrue("${w}x$h could be sampled further than $s", longSide / (s * 2) < 256)
        }
    }

    @Test
    fun badInputIsSafe() {
        assertEquals(1, sampleSizeFor(0, 100, 256))
        assertEquals(1, sampleSizeFor(100, -1, 256))
        assertEquals(1, sampleSizeFor(1000, 1000, 0))
    }

    @Test
    fun exifOrientation() {
        assertEquals(0, rotationForExifOrientation(1))
        assertEquals(180, rotationForExifOrientation(3))
        assertEquals(90, rotationForExifOrientation(6))
        assertEquals(270, rotationForExifOrientation(8))
        assertEquals(0, rotationForExifOrientation(0))
        assertEquals(0, rotationForExifOrientation(99))
    }
}
