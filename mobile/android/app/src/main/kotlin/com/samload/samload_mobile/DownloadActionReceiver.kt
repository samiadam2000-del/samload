package com.samload.samload_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class DownloadActionReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_PAUSE = "com.samload.samload_mobile.ACTION_PAUSE"
        const val ACTION_RESUME = "com.samload.samload_mobile.ACTION_RESUME"
        const val ACTION_CANCEL = "com.samload.samload_mobile.ACTION_CANCEL"
        const val EXTRA_TASK_ID = "taskId"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: return
        when (intent.action) {
            ACTION_PAUSE -> DownloadForegroundService.pauseDownload(context, taskId)
            ACTION_RESUME -> DownloadForegroundService.resumeDownload(context, taskId)
            ACTION_CANCEL -> DownloadForegroundService.cancelDownload(context, taskId)
        }
    }
}
