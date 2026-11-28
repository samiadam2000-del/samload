import { contextBridge, ipcRenderer, type IpcRendererEvent } from 'electron';
import {
  IPC_CHANNELS,
  type AppSettings,
  type ClipboardUrlEvent,
  type CookiesBrowser,
  type DownloadRequest,
  type DownloadTask,
  type HistoryItem,
  type SamLoadAPI,
  type WindowAction,
} from '../src/shared/types';

const samloadApi: SamLoadAPI = {
  analyzeUrl(url: string, cookiesBrowser?: CookiesBrowser) {
    return ipcRenderer.invoke(IPC_CHANNELS.ANALYZE_URL, url, cookiesBrowser);
  },

  startDownload(request: DownloadRequest) {
    return ipcRenderer.invoke(IPC_CHANNELS.START_DOWNLOAD, request);
  },

  startBatchDownload(requests: DownloadRequest[]) {
    return ipcRenderer.invoke(IPC_CHANNELS.START_BATCH_DOWNLOAD, requests);
  },

  pauseDownload(taskId: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.PAUSE_DOWNLOAD, taskId);
  },

  resumeDownload(taskId: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.RESUME_DOWNLOAD, taskId);
  },

  cancelDownload(taskId: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.CANCEL_DOWNLOAD, taskId);
  },

  retryDownload(taskId: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.RETRY_DOWNLOAD, taskId);
  },

  clearCompleted() {
    return ipcRenderer.invoke(IPC_CHANNELS.CLEAR_COMPLETED);
  },

  getQueue() {
    return ipcRenderer.invoke(IPC_CHANNELS.GET_QUEUE);
  },

  getHistory() {
    return ipcRenderer.invoke(IPC_CHANNELS.GET_HISTORY);
  },

  deleteHistoryItem(id: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.DELETE_HISTORY_ITEM, id);
  },

  clearHistory() {
    return ipcRenderer.invoke(IPC_CHANNELS.CLEAR_HISTORY);
  },

  openFile(filePath: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.OPEN_FILE, filePath);
  },

  openFolder(targetPath: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.OPEN_FOLDER, targetPath);
  },

  selectFolder(defaultPath?: string) {
    return ipcRenderer.invoke(IPC_CHANNELS.SELECT_FOLDER, defaultPath);
  },

  getSettings() {
    return ipcRenderer.invoke(IPC_CHANNELS.GET_SETTINGS);
  },

  updateSettings(partial: Partial<AppSettings>) {
    return ipcRenderer.invoke(IPC_CHANNELS.UPDATE_SETTINGS, partial);
  },

  getToolStatus() {
    return ipcRenderer.invoke(IPC_CHANNELS.GET_TOOL_STATUS);
  },

  updateYtDlp() {
    return ipcRenderer.invoke(IPC_CHANNELS.UPDATE_YTDLP);
  },

  readClipboard() {
    return ipcRenderer.invoke(IPC_CHANNELS.READ_CLIPBOARD);
  },

  windowControl(action: WindowAction) {
    return ipcRenderer.invoke(IPC_CHANNELS.WINDOW_CONTROL, action);
  },

  onDownloadUpdate(callback: (task: DownloadTask) => void) {
    const listener = (_event: IpcRendererEvent, task: DownloadTask) => {
      callback(task);
    };
    ipcRenderer.on(IPC_CHANNELS.EVENT_DOWNLOAD_UPDATE, listener);
    return () => {
      ipcRenderer.removeListener(IPC_CHANNELS.EVENT_DOWNLOAD_UPDATE, listener);
    };
  },

  onQueueSync(callback: (tasks: DownloadTask[]) => void) {
    const listener = (_event: IpcRendererEvent, tasks: DownloadTask[]) => {
      callback(tasks);
    };
    ipcRenderer.on(IPC_CHANNELS.EVENT_QUEUE_SYNC, listener);
    return () => {
      ipcRenderer.removeListener(IPC_CHANNELS.EVENT_QUEUE_SYNC, listener);
    };
  },

  onHistoryUpdate(callback: (items: HistoryItem[]) => void) {
    const listener = (_event: IpcRendererEvent, items: HistoryItem[]) => {
      callback(items);
    };
    ipcRenderer.on(IPC_CHANNELS.EVENT_HISTORY_UPDATE, listener);
    return () => {
      ipcRenderer.removeListener(IPC_CHANNELS.EVENT_HISTORY_UPDATE, listener);
    };
  },

  onClipboardUrl(callback: (event: ClipboardUrlEvent) => void) {
    const listener = (_event: IpcRendererEvent, payload: ClipboardUrlEvent) => {
      callback(payload);
    };
    ipcRenderer.on(IPC_CHANNELS.EVENT_CLIPBOARD_URL, listener);
    return () => {
      ipcRenderer.removeListener(IPC_CHANNELS.EVENT_CLIPBOARD_URL, listener);
    };
  },
};

contextBridge.exposeInMainWorld('samload', samloadApi);
