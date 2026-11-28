package com.samload.samload_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.EventChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.regex.Pattern
import kotlin.math.abs

data class DownloadParams(
    val taskId: String,
    val url: String,
    val mode: String,
    val quality: String,
    val format: String,
    val outputDir: String?,
    val embedThumbnail: Boolean,
    val embedMetadata: Boolean,
    val subtitleLang: String?,
    val embedSubtitles: Boolean,
    val clipStart: String?,
    val clipEnd: String?,
    val playlistItems: String?,
    val title: String?,
    val useAria2c: Boolean,
    val sponsorBlock: Boolean,
    val sponsorBlockCategories: List<String>,
    val cookiesPath: String?,
    val speedLimitKbps: Int,
    val saveToGallery: Boolean,
) {
    companion object {
        fun fromArgs(args: Map<String, Any?>): DownloadParams {
            val rawCategories = args["sponsorBlockCategories"] as? List<*>
            val categories = rawCategories?.mapNotNull { it?.toString()?.takeIf { s -> s.isNotBlank() } }
                ?: emptyList()

            return DownloadParams(
                taskId = args["taskId"]?.toString().orEmpty(),
                url = args["url"]?.toString().orEmpty(),
                mode = args["mode"]?.toString() ?: "video",
                quality = args["quality"]?.toString() ?: "best",
                format = args["format"]?.toString() ?: "mp4",
                outputDir = args["outputDir"]?.toString()?.takeIf { it.isNotBlank() },
                embedThumbnail = (args["embedThumbnail"] as? Boolean) ?: true,
                embedMetadata = (args["embedMetadata"] as? Boolean) ?: true,
                subtitleLang = args["subtitleLang"]?.toString()?.takeIf { it.isNotBlank() },
                embedSubtitles = (args["embedSubtitles"] as? Boolean) ?: false,
                clipStart = args["clipStart"]?.toString()?.takeIf { it.isNotBlank() },
                clipEnd = args["clipEnd"]?.toString()?.takeIf { it.isNotBlank() },
                playlistItems = args["playlistItems"]?.toString()?.takeIf { it.isNotBlank() },
                title = args["title"]?.toString()?.takeIf { it.isNotBlank() },
                useAria2c = (args["useAria2c"] as? Boolean) ?: true,
                sponsorBlock = (args["sponsorBlock"] as? Boolean) ?: false,
                sponsorBlockCategories = categories,
                cookiesPath = args["cookiesPath"]?.toString()?.takeIf { it.isNotBlank() },
                speedLimitKbps = (args["speedLimitKbps"] as? Number)?.toInt() ?: 0,
                saveToGallery = (args["saveToGallery"] as? Boolean) ?: true,
            )
        }
    }
}

private enum class TaskControlState {
    RUNNING,
    PAUSED,
    CANCELLED,
    FINISHED,
}

private class ManagedTask(
    val params: DownloadParams,
    val workDir: File,
    val notificationId: Int,
    @Volatile var state: TaskControlState = TaskControlState.RUNNING,
    @Volatile var job: Job? = null,
    @Volatile var lastProgress: Double = 0.0,
)

class DownloadForegroundService : Service() {

    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private lateinit var notificationManager: NotificationManager

    companion object {
        private const val TAG = "DownloadFgService"
        private const val CHANNEL_PROGRESS = "samload_downloads_progress"
        private const val CHANNEL_ALERTS = "samload_downloads_alerts"
        private const val FOREGROUND_NOTIFICATION_ID = 1001
        private const val OUTPUT_PATH_MARKER = ".samload_output_path.txt"

        private const val ACTION_START_TASK = "com.samload.samload_mobile.START_TASK"
        private const val ACTION_RESUME_TASK = "com.samload.samload_mobile.RESUME_TASK"
        private const val EXTRA_TASK_ID = "taskId"

        private val mainHandler = Handler(Looper.getMainLooper())
        private val tasks = ConcurrentHashMap<String, ManagedTask>()
        private val pendingStartParams = ConcurrentHashMap<String, DownloadParams>()

        @Volatile
        var progressSink: EventChannel.EventSink? = null

        @Volatile
        private var instance: DownloadForegroundService? = null

        // Regexes for yt-dlp progress output lines
        private val SPEED_PATTERN: Pattern = Pattern.compile("at\\s+([\\d.]+\\s*[KMGTP]?i?B/s)")
        private val TOTAL_SIZE_PATTERN: Pattern = Pattern.compile("of\\s+~?([\\d.]+)\\s*([KMGTP]?i?B)")
        private val ETA_PATTERN: Pattern = Pattern.compile("ETA\\s+([\\d:]+)")

        fun startDownload(context: Context, args: Map<String, Any?>): Boolean {
            val params = DownloadParams.fromArgs(args)
            if (params.taskId.isBlank() || params.url.isBlank()) return false

            pendingStartParams[params.taskId] = params

            val intent = Intent(context.applicationContext, DownloadForegroundService::class.java).apply {
                action = ACTION_START_TASK
                putExtra(EXTRA_TASK_ID, params.taskId)
            }
            ContextCompat.startForegroundService(context.applicationContext, intent)
            return true
        }

        fun pauseDownload(context: Context, taskId: String): Boolean {
            val task = tasks[taskId] ?: return false
            if (task.state != TaskControlState.RUNNING) return false

            task.state = TaskControlState.PAUSED
            runCatching { YoutubeDL.getInstance().destroyProcessById(taskId) }
            task.job?.cancel()

            emitProgress(
                taskId = taskId,
                status = "paused",
                progress = task.lastProgress,
            )

            instance?.showPausedNotification(task)
            instance?.stopSelfIfIdle()
            return true
        }

        fun resumeDownload(context: Context, taskId: String): Boolean {
            val task = tasks[taskId] ?: return false
            if (task.state == TaskControlState.RUNNING) return true

            val intent = Intent(context.applicationContext, DownloadForegroundService::class.java).apply {
                action = ACTION_RESUME_TASK
                putExtra(EXTRA_TASK_ID, taskId)
            }
            ContextCompat.startForegroundService(context.applicationContext, intent)
            return true
        }

        fun cancelDownload(context: Context, taskId: String): Boolean {
            val task = tasks.remove(taskId)
            pendingStartParams.remove(taskId)
            if (task == null) {
                runCatching { YoutubeDL.getInstance().destroyProcessById(taskId) }
                emitProgress(taskId = taskId, status = "cancelled", progress = 0.0)
                return true
            }

            task.state = TaskControlState.CANCELLED
            runCatching { YoutubeDL.getInstance().destroyProcessById(taskId) }
            task.job?.cancel()

            // Remove partial / temporary files in this task's work directory
            runCatching {
                if (task.workDir.exists()) {
                    task.workDir.deleteRecursively()
                }
            }

            emitProgress(
                taskId = taskId,
                status = "cancelled",
                progress = 0.0,
            )

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.cancel(task.notificationId)
            instance?.stopSelfIfIdle()
            return true
        }

        fun emitProgress(
            taskId: String,
            status: String,
            progress: Double,
            speed: String? = null,
            eta: String? = null,
            downloadedBytes: Long? = null,
            totalBytes: Long? = null,
            filePath: String? = null,
            error: String? = null,
        ) {
            val payload = hashMapOf<String, Any?>(
                "taskId" to taskId,
                "status" to status,
                "progress" to progress.coerceIn(0.0, 100.0),
                "speed" to speed,
                "eta" to eta,
                "downloadedBytes" to downloadedBytes,
                "totalBytes" to totalBytes,
                "filePath" to filePath,
                "error" to error,
            )
            mainHandler.post {
                runCatching { progressSink?.success(payload) }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        createNotificationChannels()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureForeground()

        val taskId = intent?.getStringExtra(EXTRA_TASK_ID)
        when (intent?.action) {
            ACTION_START_TASK -> {
                if (taskId != null) {
                    val params = pendingStartParams.remove(taskId)
                    if (params != null) {
                        val workDir = resolveWorkDir(params)
                        val notifId = notificationIdFor(taskId)
                        val managed = ManagedTask(
                            params = params,
                            workDir = workDir,
                            notificationId = notifId,
                        )
                        tasks[taskId] = managed
                        launchDownload(managed)
                    }
                }
            }
            ACTION_RESUME_TASK -> {
                if (taskId != null) {
                    val managed = tasks[taskId]
                    if (managed != null) {
                        managed.state = TaskControlState.RUNNING
                        launchDownload(managed)
                    }
                }
            }
        }

        return START_NOT_STICKY
    }

    override fun onDestroy() {
        instance = null
        serviceScope.cancel()
        super.onDestroy()
    }

    private fun ensureForeground() {
        val notification = buildSummaryNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                FOREGROUND_NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(FOREGROUND_NOTIFICATION_ID, notification)
        }
    }

    private fun launchDownload(task: ManagedTask) {
        val params = task.params
        val displayTitle = params.title ?: params.url

        task.job = serviceScope.launch {
            try {
                YtDlpEngine.initialize(applicationContext)

                if (!task.workDir.exists()) {
                    task.workDir.mkdirs()
                }

                emitProgress(
                    taskId = params.taskId,
                    status = "fetching",
                    progress = task.lastProgress,
                )
                showProgressNotification(task, displayTitle, task.lastProgress.toInt(), null, indeterminate = true)

                val request = buildYoutubeDLRequest(params, task.workDir)
                var lastNotifTimeMs = 0L

                val response = YoutubeDL.getInstance().execute(request, params.taskId) { progress, etaInSeconds, line ->
                    if (task.state != TaskControlState.RUNNING) return@execute

                    val cleanLine = line.orEmpty()
                    val isMerging = cleanLine.contains("[Merger]") ||
                        cleanLine.contains("[ExtractAudio]") ||
                        cleanLine.contains("[EmbedThumbnail]") ||
                        cleanLine.contains("[Metadata]") ||
                        cleanLine.contains("[Fixup") ||
                        cleanLine.contains("[SponsorBlock]")

                    val pct = if (progress >= 0f) {
                        progress.toDouble().coerceIn(0.0, 100.0)
                    } else {
                        task.lastProgress
                    }
                    if (pct > task.lastProgress) {
                        task.lastProgress = pct
                    }

                    val speed = extractGroup(SPEED_PATTERN, cleanLine)
                    val eta = extractGroup(ETA_PATTERN, cleanLine) ?: formatEta(etaInSeconds)
                    val totalBytes = parseTotalBytes(cleanLine)
                    val downloadedBytes = if (totalBytes != null && pct > 0.0) {
                        (totalBytes * (pct / 100.0)).toLong()
                    } else {
                        null
                    }

                    val status = if (isMerging) "merging" else "downloading"
                    emitProgress(
                        taskId = params.taskId,
                        status = status,
                        progress = if (isMerging) 99.0 else pct,
                        speed = speed,
                        eta = eta,
                        downloadedBytes = downloadedBytes,
                        totalBytes = totalBytes,
                    )

                    val now = System.currentTimeMillis()
                    if (now - lastNotifTimeMs >= 750L) {
                        lastNotifTimeMs = now
                        val subtitle = if (isMerging) {
                            "Merging / processing…"
                        } else {
                            buildString {
                                append("${pct.toInt()}%")
                                if (!speed.isNullOrBlank()) append(" • $speed")
                                if (!eta.isNullOrBlank()) append(" • ETA $eta")
                            }
                        }
                        showProgressNotification(
                            task = task,
                            title = displayTitle,
                            progressPct = pct.toInt(),
                            subtitle = subtitle,
                            indeterminate = isMerging,
                        )
                    }
                }

                // If paused or cancelled while executing, do not emit completed
                if (task.state != TaskControlState.RUNNING) {
                    return@launch
                }

                val downloadedFile = locateOutputFile(task.workDir, response.out)
                val isAudio = params.mode == "audio"

                val saveResult: MediaSaveResult? = if (downloadedFile != null) {
                    if (params.saveToGallery) {
                        MediaStoreSaver.saveToGallery(applicationContext, downloadedFile, isAudio)
                    } else {
                        MediaSaveResult(
                            filePath = downloadedFile.absolutePath,
                            contentUri = MediaStoreSaver.buildFileProviderUri(applicationContext, downloadedFile),
                            mimeType = MediaStoreSaver.resolveMimeType(downloadedFile, isAudio),
                        )
                    }
                } else {
                    null
                }

                val finalPath = saveResult?.filePath ?: downloadedFile?.absolutePath ?: task.workDir.absolutePath
                task.state = TaskControlState.FINISHED
                task.lastProgress = 100.0
                tasks.remove(params.taskId)

                emitProgress(
                    taskId = params.taskId,
                    status = "completed",
                    progress = 100.0,
                    filePath = finalPath,
                )

                showCompletedNotification(
                    task = task,
                    title = displayTitle,
                    saveResult = saveResult,
                )
            } catch (e: CancellationException) {
                // Handled by pauseDownload or cancelDownload
                Log.d(TAG, "Task ${params.taskId} coroutine cancelled (state=${task.state})")
            } catch (e: Exception) {
                if (task.state == TaskControlState.PAUSED || task.state == TaskControlState.CANCELLED) {
                    return@launch
                }
                Log.e(TAG, "Download failed for ${params.taskId}", e)
                task.state = TaskControlState.FINISHED
                tasks.remove(params.taskId)

                val errorMsg = e.message?.take(400) ?: "Download failed"
                emitProgress(
                    taskId = params.taskId,
                    status = "failed",
                    progress = task.lastProgress,
                    error = errorMsg,
                )
                showFailedNotification(task, displayTitle, errorMsg)
            } finally {
                stopSelfIfIdle()
            }
        }
    }

    private fun buildYoutubeDLRequest(
        params: DownloadParams,
        workDir: File,
    ): YoutubeDLRequest {
        val request = YoutubeDLRequest(params.url)
        request.addOption("--continue")
        request.addOption("--no-mtime")
        request.addOption("--no-warnings")
        request.addOption("-o", "${workDir.absolutePath}/%(title).120B.%(ext)s")
        request.addOption("--print", "after_move:filepath")

        val isAudio = params.mode == "audio"
        if (isAudio) {
            request.addOption("-x")
            request.addOption("--audio-format", params.format)
            val audioQuality = when (params.quality.lowercase()) {
                "320", "320k" -> "320K"
                "256", "256k" -> "256K"
                "192", "192k" -> "192K"
                "128", "128k" -> "128K"
                else -> "0"
            }
            request.addOption("--audio-quality", audioQuality)
        } else {
            val formatSelector = buildVideoFormatSelector(params.quality)
            request.addOption("-f", formatSelector)
            request.addOption("--merge-output-format", params.format)
        }

        // WAV container does not support embedded cover art in ffmpeg/yt-dlp
        if (params.embedThumbnail && !(isAudio && params.format.equals("wav", ignoreCase = true))) {
            request.addOption("--embed-thumbnail")
        }
        if (params.embedMetadata) {
            request.addOption("--embed-metadata")
        }

        if (!params.subtitleLang.isNullOrBlank()) {
            request.addOption("--write-subs")
            request.addOption("--write-auto-subs")
            request.addOption("--sub-langs", params.subtitleLang)
            if (params.embedSubtitles && !isAudio) {
                request.addOption("--embed-subs")
            }
        }

        val hasClip = !params.clipStart.isNullOrBlank() || !params.clipEnd.isNullOrBlank()
        if (hasClip) {
            val start = params.clipStart ?: "00:00"
            val end = params.clipEnd ?: "inf"
            request.addOption("--download-sections", "*$start-$end")
            request.addOption("--force-keyframes-at-cuts")
        }

        if (!params.playlistItems.isNullOrBlank()) {
            request.addOption("--playlist-items", params.playlistItems)
        }

        if (params.speedLimitKbps > 0) {
            request.addOption("--limit-rate", "${params.speedLimitKbps}K")
        }

        val effectiveCookies = YtDlpEngine.resolveEffectiveCookiesPath(applicationContext, params.cookiesPath)
        if (effectiveCookies != null) {
            request.addOption("--cookies", effectiveCookies)
        }

        if (params.useAria2c && YtDlpEngine.aria2cFound && !hasClip) {
            request.addOption("--downloader", "libaria2c.so")
            request.addOption("--downloader-args", "aria2c:'-x 8 -s 8 -k 1M'")
        }

        if (params.sponsorBlock && params.sponsorBlockCategories.isNotEmpty()) {
            request.addOption(
                "--sponsorblock-remove",
                params.sponsorBlockCategories.joinToString(","),
            )
        }

        return request
    }

    private fun buildVideoFormatSelector(quality: String): String {
        val q = quality.trim().lowercase()
        if (q.isEmpty() || q == "best") {
            return "bestvideo+bestaudio/best"
        }
        val height = q.removeSuffix("p").toIntOrNull()
        if (height != null && height > 0) {
            return "bestvideo[height<=$height]+bestaudio/best[height<=$height]/best"
        }
        // Specific format_id
        return "$quality+bestaudio/$quality/best"
    }

    private fun resolveWorkDir(params: DownloadParams): File {
        if (!params.outputDir.isNullOrBlank()) {
            val custom = File(params.outputDir)
            if (custom.exists() || custom.mkdirs()) {
                return custom
            }
        }
        val base = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir
        return File(base, "SamLoad/${params.taskId}")
    }

    private fun locateOutputFile(workDir: File, stdout: String?): File? {
        if (!stdout.isNullOrBlank()) {
            val printedPath = stdout.lineSequence()
                .map { it.trim() }
                .filter { it.isNotEmpty() }
                .lastOrNull { File(it).let { f -> f.exists() && f.isFile } }
            if (printedPath != null) {
                return File(printedPath)
            }
        }
        return workDir.listFiles()
            ?.filter {
                it.isFile &&
                    !it.name.startsWith(".") &&
                    !it.name.endsWith(".part") &&
                    !it.name.endsWith(".ytdl") &&
                    !it.name.endsWith(".temp")
            }
            ?.maxByOrNull { it.lastModified() }
    }

    private fun stopSelfIfIdle() {
        val hasRunning = tasks.values.any { it.state == TaskControlState.RUNNING }
        if (!hasRunning && pendingStartParams.isEmpty()) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    private fun notificationIdFor(taskId: String): Int {
        return 2000 + (abs(taskId.hashCode()) % 50000)
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val progressChannel = NotificationChannel(
                CHANNEL_PROGRESS,
                "Active Downloads",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Live download progress for SamLoad"
                setShowBadge(false)
            }

            val alertsChannel = NotificationChannel(
                CHANNEL_ALERTS,
                "Download Alerts",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Completed and failed download notifications"
            }

            notificationManager.createNotificationChannel(progressChannel)
            notificationManager.createNotificationChannel(alertsChannel)
        }
    }

    private fun buildSummaryNotification(): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(this, CHANNEL_PROGRESS)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("SamLoad")
            .setContentText("Managing downloads in background")
            .setContentIntent(contentIntent)
            .setOngoing(true)
            .setSilent(true)
            .build()
    }

    private fun showProgressNotification(
        task: ManagedTask,
        title: String,
        progressPct: Int,
        subtitle: String?,
        indeterminate: Boolean,
    ) {
        val pauseIntent = buildActionPendingIntent(
            DownloadActionReceiver.ACTION_PAUSE,
            task.params.taskId,
            task.notificationId * 10 + 1,
        )
        val cancelIntent = buildActionPendingIntent(
            DownloadActionReceiver.ACTION_CANCEL,
            task.params.taskId,
            task.notificationId * 10 + 2,
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_PROGRESS)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(subtitle ?: "Preparing download…")
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setSilent(true)
            .setProgress(100, progressPct.coerceIn(0, 100), indeterminate)
            .addAction(android.R.drawable.ic_media_pause, "Pause", pauseIntent)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Cancel", cancelIntent)

        notificationManager.notify(task.notificationId, builder.build())
    }

    private fun showPausedNotification(task: ManagedTask) {
        val title = task.params.title ?: task.params.url
        val resumeIntent = buildActionPendingIntent(
            DownloadActionReceiver.ACTION_RESUME,
            task.params.taskId,
            task.notificationId * 10 + 3,
        )
        val cancelIntent = buildActionPendingIntent(
            DownloadActionReceiver.ACTION_CANCEL,
            task.params.taskId,
            task.notificationId * 10 + 4,
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_PROGRESS)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText("Paused (${task.lastProgress.toInt()}%)")
            .setOngoing(false)
            .setSilent(true)
            .setProgress(100, task.lastProgress.toInt().coerceIn(0, 100), false)
            .addAction(android.R.drawable.ic_media_play, "Resume", resumeIntent)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Cancel", cancelIntent)

        notificationManager.notify(task.notificationId, builder.build())
    }

    private fun showCompletedNotification(
        task: ManagedTask,
        title: String,
        saveResult: MediaSaveResult?,
    ) {
        val builder = NotificationCompat.Builder(this, CHANNEL_ALERTS)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText("Download complete")
            .setAutoCancel(true)

        val uri: Uri? = saveResult?.contentUri
        val mimeType = saveResult?.mimeType ?: "*/*"

        if (uri != null) {
            val openIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mimeType)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val openPending = PendingIntent.getActivity(
                this,
                task.notificationId * 10 + 5,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val shareChooser = Intent.createChooser(shareIntent, "Share media").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val sharePending = PendingIntent.getActivity(
                this,
                task.notificationId * 10 + 6,
                shareChooser,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            builder.setContentIntent(openPending)
            builder.addAction(android.R.drawable.ic_menu_view, "Open", openPending)
            builder.addAction(android.R.drawable.ic_menu_share, "Share", sharePending)
        }

        notificationManager.notify(task.notificationId, builder.build())
    }

    private fun showFailedNotification(task: ManagedTask, title: String, errorMsg: String) {
        val builder = NotificationCompat.Builder(this, CHANNEL_ALERTS)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText("Failed: $errorMsg")
            .setAutoCancel(true)

        notificationManager.notify(task.notificationId, builder.build())
    }

    private fun buildActionPendingIntent(
        action: String,
        taskId: String,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(this, DownloadActionReceiver::class.java).apply {
            this.action = action
            putExtra(DownloadActionReceiver.EXTRA_TASK_ID, taskId)
        }
        return PendingIntent.getBroadcast(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun extractGroup(pattern: Pattern, input: String): String? {
        val matcher = pattern.matcher(input)
        return if (matcher.find()) matcher.group(1)?.trim() else null
    }

    private fun formatEta(etaSeconds: Long): String? {
        if (etaSeconds <= 0L) return null
        val hours = etaSeconds / 3600
        val minutes = (etaSeconds % 3600) / 60
        val seconds = etaSeconds % 60
        return if (hours > 0) {
            String.format("%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            String.format("%02d:%02d", minutes, seconds)
        }
    }

    private fun parseTotalBytes(line: String): Long? {
        val matcher = TOTAL_SIZE_PATTERN.matcher(line)
        if (!matcher.find()) return null
        val value = matcher.group(1)?.toDoubleOrNull() ?: return null
        val unit = matcher.group(2)?.uppercase() ?: return null
        val multiplier = when (unit) {
            "B" -> 1.0
            "KB" -> 1_000.0
            "KIB" -> 1024.0
            "MB" -> 1_000_000.0
            "MIB" -> 1024.0 * 1024.0
            "GB" -> 1_000_000_000.0
            "GIB" -> 1024.0 * 1024.0 * 1024.0
            else -> return null
        }
        return (value * multiplier).toLong()
    }
}
