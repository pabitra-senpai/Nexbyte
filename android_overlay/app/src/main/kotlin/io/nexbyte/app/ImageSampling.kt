package io.nexbyte.app

/**
 * Pure helpers for making a small preview of a saved picture (no Android classes, so they can be
 * unit tested on the JVM).
 */

/**
 * BitmapFactory's inSampleSize: a power of two, as large as possible while the decoded picture
 * stays at least [targetPx] on its longer side. Never below 1.
 */
internal fun sampleSizeFor(width: Int, height: Int, targetPx: Int): Int {
    if (width <= 0 || height <= 0 || targetPx <= 0) return 1
    val longSide = maxOf(width, height)
    var sample = 1
    while (longSide / (sample * 2) >= targetPx) sample *= 2
    return sample
}

/** Degrees to rotate a picture so it is upright, from its EXIF orientation (1..8). Unknown = 0. */
internal fun rotationForExifOrientation(orientation: Int): Int = when (orientation) {
    3, 4 -> 180
    6, 5 -> 90
    8, 7 -> 270
    else -> 0
}
