package com.samload.samload_mobile

import android.content.Context
import android.util.Log
import com.yausername.aria2c.Aria2c
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

object YtDlpEngine {
    private const val TAG = "YtDlpEngine"
    private const val COOKIES_FILENAME = "cookies.txt"

    private val initLock = Any()

    @Volatile
    var isInitialized: Boolean = false
        private set

    @Volatile
    var ytDlpFound: Boolean = false
        private set

    @Volatile
    var ffmpegFound: Boolean = false
        private set

    @Volatile
    var aria2cFound: Boolean = false
        private set

    fun initialize(context: Context): Boolean {
        if (isInitialized && ytDlpFound) return true

        synchronized(initLock) {
            if (isInitialized && ytDlpFound) return true
            val appContext = context.applicationContext

            try {
                YoutubeDL.getInstance().init(appContext)
                ytDlpFound = true
            } catch (e: Exception) {
                Log.e(TAG, "Failed to initialize YoutubeDL", e)
                ytDlpFound = false
                throw e
            }

            try {
                FFmpeg.getInstance().init(appContext)
                ffmpegFound = true
            } catch (e: Exception) {
                Log.w(TAG, "Failed to initialize FFmpeg", e)
                ffmpegFound = false
            }

            try {
                Aria2c.getInstance().init(appContext)
                aria2cFound = true
            } catch (e: Exception) {
                Log.w(TAG, "Failed to initialize Aria2c", e)
                aria2cFound = false
            }

            isInitialized = ytDlpFound
            return isInitialized
        }
    }

    fun cookiesFile(context: Context): File {
        return File(context.applicationContext.filesDir, COOKIES_FILENAME)
    }

    fun saveCookiesFile(context: Context, content: String): String {
        val file = cookiesFile(context)
        file.writeText(content, Charsets.UTF_8)
        return file.absolutePath
    }

    fun clearCookiesFile(context: Context): Boolean {
        val file = cookiesFile(context)
        return if (file.exists()) file.delete() else true
    }

    fun hasCookiesFile(context: Context): Boolean {
        val file = cookiesFile(context)
        return file.exists() && file.length() > 0L
    }

    fun resolveEffectiveCookiesPath(context: Context, requestedPath: String?): String? {
        if (!requestedPath.isNullOrBlank()) {
            val f = File(requestedPath)
            if (f.exists() && f.length() > 0L) return f.absolutePath
        }
        val defaultFile = cookiesFile(context)
        return if (defaultFile.exists() && defaultFile.length() > 0L) {
            defaultFile.absolutePath
        } else {
            null
        }
    }

    fun getToolStatus(context: Context): Map<String, Any?> {
        val appContext = context.applicationContext
        if (!isInitialized) {
            runCatching { initialize(appContext) }
        }

        val ytVersion = runCatching {
            YoutubeDL.getInstance().version(appContext)
        }.getOrNull()

        val nativeLibDir = appContext.applicationInfo.nativeLibraryDir
        val ffmpegPath = File(nativeLibDir, "libffmpeg.so").takeIf { it.exists() }?.absolutePath
        val ytDlpBinDir = File(appContext.noBackupFilesDir, "youtubedl-android/yt-dlp/yt-dlp")
            .takeIf { it.exists() }?.absolutePath

        return mapOf(
            "ytDlpVersion" to ytVersion,
            "ffmpegVersion" to if (ffmpegFound) "bundled" else null,
            "ytDlpFound" to ytDlpFound,
            "ffmpegFound" to ffmpegFound,
            "aria2cFound" to aria2cFound,
            "ytDlpPath" to ytDlpBinDir,
            "ffmpegPath" to ffmpegPath,
        )
    }

    fun updateYtDlp(context: Context): Map<String, Any?> {
        val appContext = context.applicationContext
        initialize(appContext)

        return try {
            val status = YoutubeDL.getInstance().updateYoutubeDL(
                appContext,
                YoutubeDL.UpdateChannel.STABLE,
            )
            val version = runCatching {
                YoutubeDL.getInstance().version(appContext)
            }.getOrNull()

            when (status) {
                YoutubeDL.UpdateStatus.DONE -> mapOf(
                    "success" to true,
                    "message" to "yt-dlp updated successfully.",
                    "version" to version,
                )
                YoutubeDL.UpdateStatus.ALREADY_UP_TO_DATE -> mapOf(
                    "success" to true,
                    "message" to "yt-dlp is already up to date.",
                    "version" to version,
                )
                null -> mapOf(
                    "success" to false,
                    "message" to "Update returned no status.",
                    "version" to version,
                )
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to update yt-dlp", e)
            mapOf(
                "success" to false,
                "message" to (e.message ?: "Failed to update yt-dlp"),
                "version" to runCatching { YoutubeDL.getInstance().version(appContext) }.getOrNull(),
            )
        }
    }

    fun analyzeUrl(
        context: Context,
        url: String,
        cookiesPath: String?,
    ): Map<String, Any?> {
        val appContext = context.applicationContext
        initialize(appContext)

        val request = YoutubeDLRequest(url).apply {
            addOption("--dump-single-json")
            addOption("--flat-playlist")
            addOption("--no-warnings")
            addOption("--skip-download")
            val effectiveCookies = resolveEffectiveCookiesPath(appContext, cookiesPath)
            if (effectiveCookies != null) {
                addOption("--cookies", effectiveCookies)
            }
        }

        val response = YoutubeDL.getInstance().execute(request)
        val rawOut = response.out?.trim().orEmpty()
        if (rawOut.isEmpty()) {
            val errMsg = response.err?.trim().takeUnless { it.isNullOrEmpty() }
                ?: "yt-dlp returned an empty metadata response."
            throw IllegalStateException(errMsg)
        }

        // yt-dlp may output multiple lines if warnings leak; find the JSON object line
        val jsonLine = rawOut.lineSequence()
            .map { it.trim() }
            .lastOrNull { it.startsWith("{") && it.endsWith("}") }
            ?: rawOut

        val root = JSONObject(jsonLine)
        return parseVideoInfoJson(root, url)
    }

    private fun parseVideoInfoJson(root: JSONObject, originalUrl: String): Map<String, Any?> {
        val type = root.optString("_type", "")
        val entriesJson = root.optJSONArray("entries")
        val isPlaylist = type == "playlist" || (entriesJson != null && entriesJson.length() > 0)

        val entries = mutableListOf<Map<String, Any?>>()
        if (entriesJson != null) {
            for (i in 0 until entriesJson.length()) {
                val item = entriesJson.optJSONObject(i) ?: continue
                val entryId = item.optString("id", "")
                val entryUrl = item.optString("webpage_url").takeIf { it.isNotBlank() }
                    ?: item.optString("url").takeIf { it.isNotBlank() }
                    ?: originalUrl
                val entryThumb = extractBestThumbnail(item)
                entries.add(
                    mapOf(
                        "index" to (i + 1),
                        "id" to entryId,
                        "title" to item.optString("title", "Video ${i + 1}"),
                        "url" to entryUrl,
                        "duration" to optIntOrNull(item, "duration"),
                        "thumbnail" to entryThumb,
                        "uploader" to (optStringOrNull(item, "uploader")
                            ?: optStringOrNull(item, "channel")),
                    ),
                )
            }
        }

        val formats = mutableListOf<Map<String, Any?>>()
        val heightsSet = sortedSetOf<Int>(compareByDescending { it })
        val formatsJson = root.optJSONArray("formats")
        if (formatsJson != null) {
            for (i in 0 until formatsJson.length()) {
                val f = formatsJson.optJSONObject(i) ?: continue
                val formatId = f.optString("format_id", "")
                if (formatId.isBlank()) continue

                val vcodec = optStringOrNull(f, "vcodec")
                val acodec = optStringOrNull(f, "acodec")
                val hasVideo = !vcodec.isNullOrBlank() && vcodec != "none"
                val hasAudio = !acodec.isNullOrBlank() && acodec != "none"

                val height = optIntOrNull(f, "height")
                val width = optIntOrNull(f, "width")
                if (hasVideo && height != null && height > 0) {
                    heightsSet.add(height)
                }

                val resolution = optStringOrNull(f, "resolution")
                    ?: when {
                        width != null && height != null -> "${width}x$height"
                        height != null -> "${height}p"
                        hasAudio && !hasVideo -> "audio only"
                        else -> ""
                    }

                formats.add(
                    mapOf(
                        "formatId" to formatId,
                        "ext" to f.optString("ext", ""),
                        "resolution" to resolution,
                        "height" to height,
                        "width" to width,
                        "fps" to optDoubleOrNull(f, "fps"),
                        "vcodec" to vcodec,
                        "acodec" to acodec,
                        "abr" to optDoubleOrNull(f, "abr"),
                        "tbr" to optDoubleOrNull(f, "tbr"),
                        "filesize" to optLongOrNull(f, "filesize"),
                        "filesizeApprox" to optLongOrNull(f, "filesize_approx"),
                        "formatNote" to optStringOrNull(f, "format_note"),
                        "hasVideo" to hasVideo,
                        "hasAudio" to hasAudio,
                    ),
                )
            }
        }

        val subtitles = parseSubtitles(root)
        val webpageUrl = optStringOrNull(root, "webpage_url") ?: originalUrl
        val title = optStringOrNull(root, "title") ?: "Untitled"
        val thumbnail = extractBestThumbnail(root)
            ?: entries.firstOrNull()?.get("thumbnail") as? String

        return mapOf(
            "id" to root.optString("id", ""),
            "url" to webpageUrl,
            "webpageUrl" to webpageUrl,
            "title" to title,
            "uploader" to optStringOrNull(root, "uploader"),
            "channel" to (optStringOrNull(root, "channel") ?: optStringOrNull(root, "uploader")),
            "duration" to optIntOrNull(root, "duration"),
            "thumbnail" to thumbnail,
            "extractor" to optStringOrNull(root, "extractor"),
            "extractorKey" to optStringOrNull(root, "extractor_key"),
            "uploadDate" to optStringOrNull(root, "upload_date"),
            "viewCount" to optLongOrNull(root, "view_count"),
            "description" to optStringOrNull(root, "description"),
            "isLive" to root.optBoolean("is_live", false),
            "isPlaylist" to isPlaylist,
            "playlistCount" to if (isPlaylist) {
                optIntOrNull(root, "playlist_count") ?: entries.size
            } else {
                null
            },
            "playlistTitle" to if (isPlaylist) title else optStringOrNull(root, "playlist_title"),
            "entries" to entries,
            "formats" to formats,
            "subtitles" to subtitles,
            "availableHeights" to heightsSet.toList(),
        )
    }

    private fun parseSubtitles(root: JSONObject): List<Map<String, Any?>> {
        val result = mutableListOf<Map<String, Any?>>()
        val seenKeys = mutableSetOf<String>()

        fun extractFrom(obj: JSONObject?, isAuto: Boolean) {
            if (obj == null) return
            val keys = obj.keys()
            while (keys.hasNext()) {
                val lang = keys.next()
                if (lang == "live_chat") continue
                val key = "$lang:$isAuto"
                if (!seenKeys.add(key)) continue

                val tracks = obj.optJSONArray(lang)
                var name = lang
                var ext: String? = null
                if (tracks != null && tracks.length() > 0) {
                    val first = tracks.optJSONObject(0)
                    if (first != null) {
                        name = optStringOrNull(first, "name") ?: lang
                        ext = optStringOrNull(first, "ext")
                    }
                }
                result.add(
                    mapOf(
                        "lang" to lang,
                        "name" to name,
                        "ext" to ext,
                        "isAuto" to isAuto,
                    ),
                )
            }
        }

        extractFrom(root.optJSONObject("subtitles"), isAuto = false)
        extractFrom(root.optJSONObject("automatic_captions"), isAuto = true)
        return result
    }

    private fun extractBestThumbnail(obj: JSONObject): String? {
        optStringOrNull(obj, "thumbnail")?.let { return it }
        val thumbnails: JSONArray = obj.optJSONArray("thumbnails") ?: return null
        for (i in thumbnails.length() - 1 downTo 0) {
            val t = thumbnails.optJSONObject(i) ?: continue
            val url = optStringOrNull(t, "url")
            if (!url.isNullOrBlank()) return url
        }
        return null
    }

    private fun optStringOrNull(obj: JSONObject, key: String): String? {
        if (!obj.has(key) || obj.isNull(key)) return null
        return obj.optString(key).takeIf { it.isNotBlank() && it != "null" }
    }

    private fun optIntOrNull(obj: JSONObject, key: String): Int? {
        if (!obj.has(key) || obj.isNull(key)) return null
        val v = obj.opt(key)
        return when (v) {
            is Number -> v.toInt()
            is String -> v.toDoubleOrNull()?.toInt()
            else -> null
        }
    }

    private fun optLongOrNull(obj: JSONObject, key: String): Long? {
        if (!obj.has(key) || obj.isNull(key)) return null
        val v = obj.opt(key)
        return when (v) {
            is Number -> v.toLong()
            is String -> v.toDoubleOrNull()?.toLong()
            else -> null
        }
    }

    private fun optDoubleOrNull(obj: JSONObject, key: String): Double? {
        if (!obj.has(key) || obj.isNull(key)) return null
        val v = obj.opt(key)
        return when (v) {
            is Number -> v.toDouble()
            is String -> v.toDoubleOrNull()
            else -> null
        }
    }
}
