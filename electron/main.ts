import { app, BrowserWindow, clipboard, dialog, ipcMain, nativeTheme, shell } from 'electron';
import fs from 'node:fs';
import path from 'node:path';
import {
  IPC_CHANNELS,
  type AppSettings,
  type CookiesBrowser,
  type DownloadRequest,
  type WindowAction,
} from '../src/shared/types';
import { ClipboardMonitor } from './clipboardMonitor';
import { DownloadManager } from './downloadManager';
import {
  clearHistory,
  deleteHistoryItem,
  getHistory,
  getSettings,
  updateSettings,
} from './store';
import { analyzeUrl, getToolStatus, updateYtDlp } from './ytdlp';

let mainWindow: BrowserWindow | null = null;
let downloadManager: DownloadManager | null = null;
let clipboardMonitor: ClipboardMonitor | null = null;
let isQuitting = false;

function sendToRenderer(channel: string, payload: unknown): void {
  if (mainWindow && !mainWindow.isDestroyed() && !mainWindow.webContents.isDestroyed()) {
    mainWindow.webContents.send(channel, payload);
  }
}

function resolveWindowBackgroundColor(theme: AppSettings['theme']): string {
  const isDark =
    theme === 'dark' || (theme === 'system' && nativeTheme.shouldUseDarkColors);
  return isDark ? '#09090B' : '#F2F4F8';
}

function createWindow(): void {
  const icoPath = path.join(__dirname, '..', 'assets', 'icon.ico');
  const pngPath = path.join(__dirname, '..', 'assets', 'icon-256.png');
  const windowIcon = fs.existsSync(icoPath)
    ? icoPath
    : fs.existsSync(pngPath)
      ? pngPath
      : undefined;
  const initialSettings = getSettings();

  mainWindow = new BrowserWindow({
    width: 1260,
    height: 820,
    minWidth: 1020,
    minHeight: 680,
    frame: false,
    show: false,
    icon: windowIcon,
    backgroundColor: resolveWindowBackgroundColor(initialSettings.theme),
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false,
    },
  });

  mainWindow.once('ready-to-show', () => {
    mainWindow?.show();
  });

  mainWindow.on('closed', () => {
    mainWindow = null;
  });

  const devServerUrl = process.env.VITE_DEV_SERVER_URL;
  if (devServerUrl) {
    void mainWindow.loadURL(devServerUrl);
  } else {
    const indexHtml = path.join(__dirname, '../dist/index.html');
    void mainWindow.loadFile(indexHtml);
  }
}

function registerIpcHandlers(): void {
  ipcMain.handle(
    IPC_CHANNELS.ANALYZE_URL,
    async (_event, url: string, cookiesBrowser?: CookiesBrowser) => {
      const settings = getSettings();
      return analyzeUrl(url, settings, cookiesBrowser);
    }
  );

  ipcMain.handle(IPC_CHANNELS.START_DOWNLOAD, (_event, request: DownloadRequest) => {
    return downloadManager!.enqueue(request);
  });

  ipcMain.handle(IPC_CHANNELS.START_BATCH_DOWNLOAD, (_event, requests: DownloadRequest[]) => {
    return downloadManager!.enqueueBatch(requests);
  });

  ipcMain.handle(IPC_CHANNELS.PAUSE_DOWNLOAD, (_event, taskId: string) => {
    return downloadManager!.pause(taskId);
  });

  ipcMain.handle(IPC_CHANNELS.RESUME_DOWNLOAD, (_event, taskId: string) => {
    return downloadManager!.resume(taskId);
  });

  ipcMain.handle(IPC_CHANNELS.CANCEL_DOWNLOAD, (_event, taskId: string) => {
    return downloadManager!.cancel(taskId);
  });

  ipcMain.handle(IPC_CHANNELS.RETRY_DOWNLOAD, (_event, taskId: string) => {
    return downloadManager!.retry(taskId);
  });

  ipcMain.handle(IPC_CHANNELS.CLEAR_COMPLETED, () => {
    downloadManager!.clearCompleted();
  });

  ipcMain.handle(IPC_CHANNELS.GET_QUEUE, () => {
    return downloadManager!.getQueue();
  });

  ipcMain.handle(IPC_CHANNELS.GET_HISTORY, () => {
    return getHistory();
  });

  ipcMain.handle(IPC_CHANNELS.DELETE_HISTORY_ITEM, (_event, id: string) => {
    const { deleted, items } = deleteHistoryItem(id);
    if (deleted) {
      sendToRenderer(IPC_CHANNELS.EVENT_HISTORY_UPDATE, items);
    }
    return deleted;
  });

  ipcMain.handle(IPC_CHANNELS.CLEAR_HISTORY, () => {
    const items = clearHistory();
    sendToRenderer(IPC_CHANNELS.EVENT_HISTORY_UPDATE, items);
  });

  ipcMain.handle(IPC_CHANNELS.OPEN_FILE, async (_event, filePath: string) => {
    if (!filePath || !fs.existsSync(filePath)) {
      return false;
    }
    const err = await shell.openPath(filePath);
    return err === '';
  });

  ipcMain.handle(IPC_CHANNELS.OPEN_FOLDER, async (_event, targetPath: string) => {
    if (!targetPath || !fs.existsSync(targetPath)) {
      return false;
    }
    try {
      const stat = fs.statSync(targetPath);
      if (stat.isFile()) {
        shell.showItemInFolder(targetPath);
        return true;
      }
      const err = await shell.openPath(targetPath);
      return err === '';
    } catch {
      return false;
    }
  });

  ipcMain.handle(IPC_CHANNELS.SELECT_FOLDER, async (_event, defaultPath?: string) => {
    const options: Electron.OpenDialogOptions = {
      defaultPath: defaultPath || getSettings().defaultOutputDir,
      properties: ['openDirectory', 'createDirectory'],
    };
    const result = mainWindow
      ? await dialog.showOpenDialog(mainWindow, options)
      : await dialog.showOpenDialog(options);

    if (result.canceled || result.filePaths.length === 0) {
      return null;
    }
    return result.filePaths[0];
  });

  ipcMain.handle(IPC_CHANNELS.GET_SETTINGS, () => {
    return getSettings();
  });

  ipcMain.handle(IPC_CHANNELS.UPDATE_SETTINGS, (_event, partial: Partial<AppSettings>) => {
    const updated = updateSettings(partial);
    if (partial.theme && mainWindow && !mainWindow.isDestroyed()) {
      mainWindow.setBackgroundColor(resolveWindowBackgroundColor(updated.theme));
    }
    clipboardMonitor?.setEnabled(updated.clipboardMonitor);
    downloadManager?.onSettingsChanged();
    return updated;
  });

  ipcMain.handle(IPC_CHANNELS.GET_TOOL_STATUS, () => {
    return getToolStatus(getSettings());
  });

  ipcMain.handle(IPC_CHANNELS.UPDATE_YTDLP, () => {
    return updateYtDlp(getSettings());
  });

  ipcMain.handle(IPC_CHANNELS.READ_CLIPBOARD, () => {
    try {
      return clipboard.readText();
    } catch {
      return '';
    }
  });

  ipcMain.handle(IPC_CHANNELS.WINDOW_CONTROL, (_event, action: WindowAction) => {
    if (!mainWindow || mainWindow.isDestroyed()) return;
    switch (action) {
      case 'minimize':
        mainWindow.minimize();
        break;
      case 'maximize':
        mainWindow.maximize();
        break;
      case 'unmaximize':
        mainWindow.unmaximize();
        break;
      case 'toggle-maximize':
        if (mainWindow.isMaximized()) {
          mainWindow.unmaximize();
        } else {
          mainWindow.maximize();
        }
        break;
      case 'close':
        mainWindow.close();
        break;
    }
  });
}

const gotSingleInstanceLock = app.requestSingleInstanceLock();
if (!gotSingleInstanceLock) {
  app.quit();
} else {
  app.on('second-instance', () => {
    if (mainWindow) {
      if (mainWindow.isMinimized()) mainWindow.restore();
      mainWindow.focus();
    }
  });

  app.whenReady().then(() => {
    downloadManager = new DownloadManager({
      onDownloadUpdate: (task) => sendToRenderer(IPC_CHANNELS.EVENT_DOWNLOAD_UPDATE, task),
      onQueueSync: (tasks) => sendToRenderer(IPC_CHANNELS.EVENT_QUEUE_SYNC, tasks),
      onHistoryUpdate: (items) => sendToRenderer(IPC_CHANNELS.EVENT_HISTORY_UPDATE, items),
    });

    clipboardMonitor = new ClipboardMonitor((event) => {
      sendToRenderer(IPC_CHANNELS.EVENT_CLIPBOARD_URL, event);
    });

    registerIpcHandlers();
    createWindow();

    const settings = getSettings();
    if (settings.clipboardMonitor) {
      clipboardMonitor.start();
    }

    app.on('activate', () => {
      if (BrowserWindow.getAllWindows().length === 0) {
        createWindow();
      }
    });
  });

  app.on('before-quit', (event) => {
    clipboardMonitor?.stop();
    if (!isQuitting && downloadManager) {
      isQuitting = true;
      event.preventDefault();
      void downloadManager.shutdown().finally(() => {
        app.quit();
      });
    }
  });

  app.on('window-all-closed', () => {
    if (process.platform !== 'darwin') {
      app.quit();
    }
  });
}
