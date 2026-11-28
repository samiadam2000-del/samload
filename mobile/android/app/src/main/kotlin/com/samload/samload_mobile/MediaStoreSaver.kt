package com.samload.samload_mobile

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

data class MediaSaveResult(
    val filePath: String,
    val contentUri: Uri?,
    val mimeType: String,
)

object MediaStoreSaver {

    private const val FOLDER_NAME = "SamLoad"

    fun saveToGallery(
        context: Context,
        sourceFile: File,
        isAudio: Boolean,
    ): MediaSaveResult {
        val mimeType = resolveMimeType(sourceFile, isAudio)

        if (!sourceFile.exists() || !sourceFile.isFile) {
            return MediaSaveResult(
                filePath = sourceFile.absolutePath,
                contentUri = null,
                mimeType = mimeType,
            )
        }

        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveWithMediaStoreApi29Plus(context, sourceFile, isAudio, mimeType)
        } else {
            saveLegacyExternalStorage(context, sourceFile, isAudio, mimeType)
        }
    }

    private fun saveWithMediaStoreApi29Plus(
        context: Context,
        sourceFile: File,
        isAudio: Boolean,
        mimeType: String,
    ): MediaSaveResult {
        val resolver = context.contentResolver
        val collectionUri = if (isAudio) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        } else {
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        }

        val relativeDir = if (isAudio) {
            "${Environment.DIRECTORY_MUSIC}/$FOLDER_NAME"
        } else {
            "${Environment.DIRECTORY_MOVIES}/$FOLDER_NAME"
        }

        val displayName = sourceFile.name
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, relativeDir)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }

        val insertedUri = resolver.insert(collectionUri, values)
            ?: return MediaSaveResult(
                filePath = sourceFile.absolutePath,
                contentUri = buildFileProviderUri(context, sourceFile),
                mimeType = mimeType,
            )

        try {
            resolver.openOutputStream(insertedUri)?.use { output ->
                FileInputStream(sourceFile).use { input ->
                    input.copyTo(output, bufferSize = 64 * 1024)
                }
            } ?: throw IllegalStateException("Failed to open MediaStore output stream")

            val completeValues = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            resolver.update(insertedUri, completeValues, null, null)

            val resolvedPath = queryDataPath(context, insertedUri)
                ?: File(
                    Environment.getExternalStorageDirectory(),
                    "$relativeDir/$displayName",
                ).absolutePath

            // Clean up staged file once safely persisted in MediaStore
            runCatching { sourceFile.delete() }

            return MediaSaveResult(
                filePath = resolvedPath,
                contentUri = insertedUri,
                mimeType = mimeType,
            )
        } catch (e: Exception) {
            runCatching { resolver.delete(insertedUri, null, null) }
            return MediaSaveResult(
                filePath = sourceFile.absolutePath,
                contentUri = buildFileProviderUri(context, sourceFile),
                mimeType = mimeType,
            )
        }
    }

    @Suppress("DEPRECATION")
    private fun saveLegacyExternalStorage(
        context: Context,
        sourceFile: File,
        isAudio: Boolean,
        mimeType: String,
    ): MediaSaveResult {
        val baseDir = Environment.getExternalStoragePublicDirectory(
            if (isAudio) Environment.DIRECTORY_MUSIC else Environment.DIRECTORY_MOVIES,
        )
        val targetDir = File(baseDir, FOLDER_NAME)
        if (!targetDir.exists()) {
            targetDir.mkdirs()
        }

        val targetFile = uniqueTargetFile(targetDir, sourceFile.name)
        return try {
            FileInputStream(sourceFile).use { input ->
                FileOutputStream(targetFile).use { output ->
                    input.copyTo(output, bufferSize = 64 * 1024)
                }
            }

            MediaScannerConnection.scanFile(
                context.applicationContext,
                arrayOf(targetFile.absolutePath),
                arrayOf(mimeType),
                null,
            )

            runCatching { sourceFile.delete() }

            MediaSaveResult(
                filePath = targetFile.absolutePath,
                contentUri = buildFileProviderUri(context, targetFile),
                mimeType = mimeType,
            )
        } catch (e: Exception) {
            MediaSaveResult(
                filePath = sourceFile.absolutePath,
                contentUri = buildFileProviderUri(context, sourceFile),
                mimeType = mimeType,
            )
        }
    }

    private fun queryDataPath(context: Context, uri: Uri): String? {
        return runCatching {
            context.contentResolver.query(
                uri,
                arrayOf(MediaStore.MediaColumns.DATA),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                    if (idx >= 0) cursor.getString(idx) else null
                } else {
                    null
                }
            }
        }.getOrNull()?.takeIf { it.isNotBlank() }
    }

    private fun uniqueTargetFile(dir: File, fileName: String): File {
        var candidate = File(dir, fileName)
        if (!candidate.exists()) return candidate

        val dotIndex = fileName.lastIndexOf('.')
        val base = if (dotIndex > 0) fileName.substring(0, dotIndex) else fileName
        val ext = if (dotIndex > 0) fileName.substring(dotIndex) else ""
        var counter = 1
        while (candidate.exists()) {
            candidate = File(dir, "$base ($counter)$ext")
            counter++
        }
        return candidate
    }

    fun buildFileProviderUri(context: Context, file: File): Uri? {
        return runCatching {
            FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                file,
            )
        }.getOrNull()
    }

    fun resolveMimeType(file: File, isAudio: Boolean): String {
        val ext = file.extension.lowercase()
        return when (ext) {
            "mp4", "m4v" -> "video/mp4"
            "mkv" -> "video/x-matroska"
            "webm" -> if (isAudio) "audio/webm" else "video/webm"
            "mp3" -> "audio/mpeg"
            "m4a" -> "audio/mp4"
            "wav" -> "audio/wav"
            "opus" -> "audio/opus"
            "ogg" -> "audio/ogg"
            "flac" -> "audio/flac"
            else -> MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext)
                ?: if (isAudio) "audio/*" else "video/*"
        }
    }
}
