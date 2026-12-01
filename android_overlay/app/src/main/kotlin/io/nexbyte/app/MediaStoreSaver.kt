package io.nexbyte.app

import android.Manifest
import android.content.ContentResolver
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.database.Cursor
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream

/**
 * Saves files so they show up in Files and Gallery: into Download/Nexbyte, or into a folder the
 * user picked with the system folder picker (a "tree" URI the app keeps access to).
 *
 * A name that already exists is never overwritten: the file becomes "name (1).ext",
 * "name (2).ext", ... The same rule is used in every place files can go.
 */
object MediaStoreSaver {

    /**
     * Saves [src] as [displayName]. When [treeUri] is set the file goes into that folder; if the
     * folder cannot be used any more (deleted, access taken away, SD card removed) the file is
     * saved in Download/Nexbyte instead and the result has fallback = true, so nothing is lost.
     */
    fun save(ctx: Context, src: File, displayName: String, mime: String, treeUri: String? = null): Map<String, Any?> {
        val name = displayName.replace(Regex("[\\\\/:*?\"<>|]"), "_")
        if (!treeUri.isNullOrEmpty()) {
            try {
                return saveToTree(ctx, src, name, mime, Uri.parse(treeUri))
            } catch (e: Throwable) {
                return saveDefault(ctx, src, name, mime) + mapOf("fallback" to true)
            }
        }
        return saveDefault(ctx, src, name, mime)
    }

    private fun saveDefault(ctx: Context, src: File, name: String, mime: String): Map<String, Any?> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) saveQ(ctx, src, name, mime)
        else saveLegacy(ctx, src, name, mime)

    /**
     * Names promised to downloads that are still being saved. Several downloads can finish at the
     * same moment; without this they would all pick the same free name (see [NameReservations]).
     */
    private val reservations = NameReservations()

    // ------------------------------------------------------------ Download/Nexbyte (Android 10+)

    private fun saveQ(ctx: Context, src: File, name: String, mime: String): Map<String, Any?> {
        val resolver = ctx.contentResolver
        val relative = "${Environment.DIRECTORY_DOWNLOADS}/Nexbyte"
        val dirKey = "mediastore:$relative"
        val finalName = reservations.reserve(dirKey, name) { namesInDownloads(resolver, relative) }
        try {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, finalName)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, relative)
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
            // MediaStore renames a clash by itself, so the name it really used is read back.
            val savedName = displayNameOf(resolver, uri) ?: finalName
            return mapOf("uri" to uri.toString(), "path" to "", "name" to savedName, "mime" to mime, "size" to src.length())
        } finally {
            reservations.release(dirKey, finalName)
        }
    }

    /**
     * Lower-case names already in [relative] (e.g. "Download/Nexbyte"), including files that are
     * still being written (IS_PENDING). RELATIVE_PATH is matched with and without the trailing
     * slash, because a query with the wrong form silently returns nothing.
     */
    private fun namesInDownloads(resolver: ContentResolver, relative: String): Set<String> {
        val out = HashSet<String>()
        try {
            val variants = relativePathVariants(relative)
            val selection = "${MediaStore.MediaColumns.RELATIVE_PATH} IN (${variants.joinToString(",") { "?" }})"
            val args = variants.toTypedArray()
            val projection = arrayOf(MediaStore.MediaColumns.DISPLAY_NAME)
            val base = MediaStore.Downloads.EXTERNAL_CONTENT_URI
            val cursor: Cursor? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val extras = Bundle().apply {
                    putString(ContentResolver.QUERY_ARG_SQL_SELECTION, selection)
                    putStringArray(ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, args)
                    putInt(MediaStore.QUERY_ARG_MATCH_PENDING, MediaStore.MATCH_INCLUDE)
                }
                resolver.query(base, projection, extras, null)
            } else {
                queryIncludingPendingQ(resolver, base, projection, selection, args)
            }
            cursor?.use { c ->
                while (c.moveToNext()) c.getString(0)?.let { out.add(it.lowercase()) }
            }
        } catch (_: Exception) {
        }
        return out
    }

    /** Android 10 only: setIncludePending() is the way to see files that are still being written. */
    @Suppress("DEPRECATION")
    private fun queryIncludingPendingQ(
        resolver: ContentResolver,
        base: Uri,
        projection: Array<String>,
        selection: String,
        args: Array<String>,
    ): Cursor? = resolver.query(MediaStore.setIncludePending(base), projection, selection, args, null)

    // ------------------------------------------------------------ Download/Nexbyte (Android 7-9)

    @Suppress("DEPRECATION")
    private fun saveLegacy(ctx: Context, src: File, name: String, mime: String): Map<String, Any?> {
        // Android 7-9: the app asks for this before a download starts; this is the safety net.
        if (ctx.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
            throw IOException("Storage permission is not granted")
        }
        val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Nexbyte")
        dir.mkdirs()
        val dirKey = "file:${dir.absolutePath}"
        val finalName = reservations.reserve(dirKey, name) { dir.list()?.map { it.lowercase() }?.toSet() ?: emptySet() }
        val dest = File(dir, finalName)
        try {
            src.copyTo(dest)
        } finally {
            reservations.release(dirKey, finalName)
        }
        MediaScannerConnection.scanFile(ctx, arrayOf(dest.absolutePath), arrayOf(mime), null)
        val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", dest)
        return mapOf("uri" to uri.toString(), "path" to dest.absolutePath, "name" to dest.name, "mime" to mime, "size" to dest.length())
    }

    // ------------------------------------------------------------ a folder the user picked

    private fun saveToTree(ctx: Context, src: File, name: String, mime: String, tree: Uri): Map<String, Any?> {
        val resolver = ctx.contentResolver
        val granted = resolver.persistedUriPermissions.any { it.uri == tree && it.isWritePermission }
        if (!granted) throw SecurityException("No access to the chosen folder")

        val parentId = DocumentsContract.getTreeDocumentId(tree)
        val parent = DocumentsContract.buildDocumentUriUsingTree(tree, parentId)
        val dirKey = "tree:$tree"
        val finalName = reservations.reserve(dirKey, name) { childNames(resolver, tree, parentId) }
        try {
            val doc = DocumentsContract.createDocument(resolver, parent, mime, finalName)
                ?: throw IOException("Cannot create the file")
            try {
                resolver.openOutputStream(doc)!!.use { out ->
                    src.inputStream().use { it.copyTo(out) }
                }
            } catch (e: Throwable) {
                try {
                    DocumentsContract.deleteDocument(resolver, doc)
                } catch (_: Exception) {
                }
                throw e
            }
            val savedName = displayNameOf(resolver, doc) ?: finalName
            return mapOf("uri" to doc.toString(), "path" to "", "name" to savedName, "mime" to mime, "size" to src.length())
        } finally {
            reservations.release(dirKey, finalName)
        }
    }

    private fun childNames(resolver: ContentResolver, tree: Uri, parentId: String): Set<String> {
        val out = HashSet<String>()
        try {
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId)
            resolver.query(children, arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)?.use { c ->
                while (c.moveToNext()) c.getString(0)?.let { out.add(it.lowercase()) }
            }
        } catch (_: Exception) {
        }
        return out
    }

    private fun displayNameOf(resolver: ContentResolver, uri: Uri): String? = try {
        resolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) c.getString(0) else null
        }
    } catch (_: Exception) {
        null
    }

    /** Name of a picked folder, for showing it in Settings. */
    fun folderName(ctx: Context, treeUri: String): String {
        return try {
            val tree = Uri.parse(treeUri)
            val doc = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            ctx.contentResolver.query(doc, arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            } ?: "Chosen folder"
        } catch (e: Exception) {
            "Chosen folder"
        }
    }

    // ------------------------------------------------------------ previews of saved pictures

    /**
     * A small preview (about [targetPx] px on the long side) made from the SAVED picture itself,
     * as PNG when it has transparency and JPEG otherwise. Null when the file is gone or is not a
     * picture Android can decode. Used by the Library so a card shows its own picture and nothing else.
     */
    fun thumbnailBytes(ctx: Context, uri: String, path: String, targetPx: Int): ByteArray? {
        fun open(): InputStream? = try {
            if (path.isNotEmpty()) File(path).takeIf { it.exists() }?.inputStream()
            else ctx.contentResolver.openInputStream(Uri.parse(uri))
        } catch (_: Exception) {
            null
        }

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open()?.use { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

        val decode = BitmapFactory.Options().apply { inSampleSize = sampleSizeFor(bounds.outWidth, bounds.outHeight, targetPx) }
        var bitmap = open()?.use { BitmapFactory.decodeStream(it, null, decode) } ?: return null

        val degrees = try {
            open()?.use { rotationForExifOrientation(ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)) } ?: 0
        } catch (_: Exception) {
            0
        }
        if (degrees != 0) {
            val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, Matrix().apply { postRotate(degrees.toFloat()) }, true)
            if (rotated !== bitmap) bitmap.recycle()
            bitmap = rotated
        }

        val out = ByteArrayOutputStream()
        val format = if (bitmap.hasAlpha()) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
        bitmap.compress(format, 85, out)
        bitmap.recycle()
        return out.toByteArray()
    }

    // ------------------------------------------------------------ existing files

    fun exists(ctx: Context, uri: String, path: String): Boolean {
        if (path.isNotEmpty()) return File(path).exists()
        return try {
            // A file deleted outside the app can leave a stale entry behind: no row, a failed open
            // or an empty file all mean it is gone.
            val u = Uri.parse(uri)
            val hasRow = ctx.contentResolver.query(u, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)
                ?.use { it.moveToFirst() } ?: false
            hasRow && (ctx.contentResolver.openFileDescriptor(u, "r")?.use { it.statSize != 0L } ?: false)
        } catch (e: Exception) {
            false
        }
    }

    fun delete(ctx: Context, uri: String, path: String): Boolean {
        return try {
            if (path.isNotEmpty()) {
                File(path).delete()
            } else {
                val u = Uri.parse(uri)
                if (DocumentsContract.isDocumentUri(ctx, u)) DocumentsContract.deleteDocument(ctx.contentResolver, u)
                else ctx.contentResolver.delete(u, null, null) > 0
            }
        } catch (e: Exception) {
            false
        }
    }
}
