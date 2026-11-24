package io.nexbyte.app

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException

/** Saves files into Download/Nexbyte so they show up in Files and Gallery. */
object MediaStoreSaver {

    fun save(ctx: Context, src: File, displayName: String, mime: String): Map<String, Any?> {
        val name = displayName.replace(Regex("[\\\\/:*?\"<>|]"), "_")
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) saveQ(ctx, src, name, mime)
        else saveLegacy(ctx, src, name, mime)
    }

    private fun saveQ(ctx: Context, src: File, name: String, mime: String): Map<String, Any?> {
        val resolver = ctx.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/Nexbyte")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IOException("Cannot create the file")
        try {
            resolver.openOutputStream(uri)!!.use { out ->
                src.inputStream().use { it.copyTo(out) }
            }
        } catch (e: Throwable) {
            resolver.delete(uri, null, null)
            throw e
        }
        values.clear()
        values.put(MediaStore.MediaColumns.IS_PENDING, 0)
        resolver.update(uri, values, null, null)
        return mapOf("uri" to uri.toString(), "path" to "", "name" to name, "mime" to mime, "size" to src.length())
    }

    @Suppress("DEPRECATION")
    private fun saveLegacy(ctx: Context, src: File, name: String, mime: String): Map<String, Any?> {
        // Android 7-9: the app asks for this before a download starts; this is the safety net.
        if (ctx.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
            throw IOException("Storage permission is not granted")
        }
        val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Nexbyte")
        dir.mkdirs()
        var dest = File(dir, name)
        var n = 1
        while (dest.exists()) {
            val base = name.substringBeforeLast('.', name)
            val ext = name.substringAfterLast('.', "")
            dest = File(dir, if (ext.isEmpty()) "$base ($n)" else "$base ($n).$ext")
            n++
        }
        src.copyTo(dest)
        MediaScannerConnection.scanFile(ctx, arrayOf(dest.absolutePath), arrayOf(mime), null)
        val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", dest)
        return mapOf("uri" to uri.toString(), "path" to dest.absolutePath, "name" to dest.name, "mime" to mime, "size" to dest.length())
    }

    fun exists(ctx: Context, uri: String, path: String): Boolean {
        if (path.isNotEmpty()) return File(path).exists()
        return try {
            ctx.contentResolver.openFileDescriptor(Uri.parse(uri), "r")?.use { true } ?: false
        } catch (e: Exception) {
            false
        }
    }

    fun delete(ctx: Context, uri: String, path: String): Boolean {
        return try {
            if (path.isNotEmpty()) File(path).delete()
            else ctx.contentResolver.delete(Uri.parse(uri), null, null) > 0
        } catch (e: Exception) {
            false
        }
    }
}
