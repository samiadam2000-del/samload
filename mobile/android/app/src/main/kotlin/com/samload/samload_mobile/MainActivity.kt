package com.samload.samload_mobile

import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.regex.Pattern

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.samload.app/ytdlp"
        private const val PROGRESS_CHANNEL = "com.samload.app/progress"
        private const val SHARE_INTENT_CHANNEL = "com.samload.app/share_intent"

        private val URL_PATTERN: Pattern = Pattern.compile(
            "(https?://[\\w\\-._~:/?#\\[\\]@!$&'()*+,;=%]+)",
            Pattern.CASE_INSENSITIVE,
        )
    }

    private val activityScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    @Volatile
    private var initialSharedUrl: String? = null

    @Volatile
    private var shareIntentSink: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
        handleIncomingIntent(intent, isInitial = true)
    }

    override fun onResume() {
        super.onResume()
        enableHighRefreshRate()
    }

    /**
     * Request the highest supported refresh rate (e.g. 120Hz on Samsung / OnePlus / Pixel)
     * matching the display's active resolution so scrolling stays fluid.
     */
    private fun enableHighRefreshRate() {
        try {
            val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return

            val currentMode = activeDisplay.mode
            val bestMode = activeDisplay.supportedModes
                .filter {
                    it.physicalWidth == currentMode.physicalWidth &&
                        it.physicalHeight == currentMode.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return

            if (bestMode.modeId != currentMode.modeId ||
                window.attributes.preferredDisplayModeId != bestMode.modeId
            ) {
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                params.preferredRefreshRate = bestMode.refreshRate
                window.attributes = params
            }
        } catch (_: Throwable) {
            // Non-fatal: fall back to system default refresh rate.
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, isInitial = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }

        EventChannel(messenger, PROGRESS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    DownloadForegroundService.progressSink = events
                }

                override fun onCancel(arguments: Any?) {
                    DownloadForegroundService.progressSink = null
                }
            },
        )

        EventChannel(messenger, SHARE_INTENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    shareIntentSink = events
                }

                override fun onCancel(arguments: Any?) {
                    shareIntentSink = null
                }
            },
        )
    }

    override fun onDestroy() {
        DownloadForegroundService.progressSink = null
        shareIntentSink = null
        activityScope.cancel()
        super.onDestroy()
    }

    private fun handleIncomingIntent(intent: Intent?, isInitial: Boolean) {
        if (intent == null) return
        if (intent.action != Intent.ACTION_SEND || intent.type != "text/plain") return

        val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)
            ?: intent.getStringExtra(Intent.EXTRA_SUBJECT)
            ?: return

        val extractedUrl = extractUrl(sharedText) ?: return

        if (isInitial || shareIntentSink == null) {
            initialSharedUrl = extractedUrl
        } else {
            shareIntentSink?.success(extractedUrl)
        }
    }

    private fun extractUrl(text: String): String? {
        val matcher = URL_PATTERN.matcher(text)
        return if (matcher.find()) matcher.group(1)?.trim() else null
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> {
                activityScope.launch {
                    try {
                        val ok = withContext(Dispatchers.IO) {
                            YtDlpEngine.initialize(applicationContext)
                        }
                        result.success(ok)
                    } catch (e: Exception) {
                        result.error("INIT_FAILED", e.message ?: "Initialization failed", null)
                    }
                }
            }

            "analyzeUrl" -> {
                val url = call.argument<String>("url")?.trim().orEmpty()
                val cookiesPath = call.argument<String>("cookiesPath")
                if (url.isEmpty()) {
                    result.error("INVALID_ARGS", "url is required", null)
                    return
                }
                activityScope.launch {
                    try {
                        val info = withContext(Dispatchers.IO) {
                            YtDlpEngine.analyzeUrl(applicationContext, url, cookiesPath)
                        }
                        result.success(info)
                    } catch (e: Exception) {
                        result.error("ANALYZE_FAILED", e.message ?: "Failed to analyze URL", null)
                    }
                }
            }

            "startDownload" -> {
                @Suppress("UNCHECKED_CAST")
                val args = call.arguments as? Map<String, Any?>
                if (args == null) {
                    result.error("INVALID_ARGS", "Download arguments map is required", null)
                    return
                }
                try {
                    val started = DownloadForegroundService.startDownload(applicationContext, args)
                    result.success(started)
                } catch (e: Exception) {
                    result.error("START_FAILED", e.message ?: "Failed to start download", null)
                }
            }

            "pauseDownload" -> {
                val taskId = call.argument<String>("taskId").orEmpty()
                if (taskId.isEmpty()) {
                    result.error("INVALID_ARGS", "taskId is required", null)
                    return
                }
                val paused = DownloadForegroundService.pauseDownload(applicationContext, taskId)
                result.success(paused)
            }

            "resumeDownload" -> {
                val taskId = call.argument<String>("taskId").orEmpty()
                if (taskId.isEmpty()) {
                    result.error("INVALID_ARGS", "taskId is required", null)
                    return
                }
                val resumed = DownloadForegroundService.resumeDownload(applicationContext, taskId)
                result.success(resumed)
            }

            "cancelDownload" -> {
                val taskId = call.argument<String>("taskId").orEmpty()
                if (taskId.isEmpty()) {
                    result.error("INVALID_ARGS", "taskId is required", null)
                    return
                }
                val cancelled = DownloadForegroundService.cancelDownload(applicationContext, taskId)
                result.success(cancelled)
            }

            "getToolStatus" -> {
                activityScope.launch {
                    try {
                        val status = withContext(Dispatchers.IO) {
                            YtDlpEngine.getToolStatus(applicationContext)
                        }
                        result.success(status)
                    } catch (e: Exception) {
                        result.error("STATUS_FAILED", e.message ?: "Failed to inspect tools", null)
                    }
                }
            }

            "updateYtDlp" -> {
                activityScope.launch {
                    try {
                        val updateResult = withContext(Dispatchers.IO) {
                            YtDlpEngine.updateYtDlp(applicationContext)
                        }
                        result.success(updateResult)
                    } catch (e: Exception) {
                        result.error("UPDATE_FAILED", e.message ?: "Failed to update yt-dlp", null)
                    }
                }
            }

            "getInitialSharedUrl" -> {
                val url = initialSharedUrl
                initialSharedUrl = null
                result.success(url)
            }

            "saveCookiesFile" -> {
                val content = call.argument<String>("content").orEmpty()
                activityScope.launch {
                    try {
                        val path = withContext(Dispatchers.IO) {
                            YtDlpEngine.saveCookiesFile(applicationContext, content)
                        }
                        result.success(path)
                    } catch (e: Exception) {
                        result.error("COOKIES_SAVE_FAILED", e.message ?: "Failed to save cookies", null)
                    }
                }
            }

            "clearCookiesFile" -> {
                activityScope.launch {
                    try {
                        val cleared = withContext(Dispatchers.IO) {
                            YtDlpEngine.clearCookiesFile(applicationContext)
                        }
                        result.success(cleared)
                    } catch (e: Exception) {
                        result.error("COOKIES_CLEAR_FAILED", e.message ?: "Failed to clear cookies", null)
                    }
                }
            }

            "hasCookiesFile" -> {
                activityScope.launch {
                    try {
                        val exists = withContext(Dispatchers.IO) {
                            YtDlpEngine.hasCookiesFile(applicationContext)
                        }
                        result.success(exists)
                    } catch (e: Exception) {
                        result.error("COOKIES_CHECK_FAILED", e.message ?: "Failed to check cookies", null)
                    }
                }
            }

            "getAppVersion" -> {
                try {
                    val info = AppUpdaterHelper.getAppVersion(applicationContext)
                    result.success(info)
                } catch (e: Exception) {
                    result.error("VERSION_FAILED", e.message ?: "Failed to read app version", null)
                }
            }

            "installApk" -> {
                val filePath = call.argument<String>("filePath")?.trim().orEmpty()
                if (filePath.isEmpty()) {
                    result.error("INVALID_ARGS", "filePath is required", null)
                    return
                }
                try {
                    val installResult = AppUpdaterHelper.installApk(applicationContext, filePath)
                    result.success(installResult)
                } catch (e: Exception) {
                    result.error("INSTALL_FAILED", e.message ?: "Failed to launch APK installer", null)
                }
            }

            else -> result.notImplemented()
        }
    }
}
