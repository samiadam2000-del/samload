import type {
  AppSettings,
  ClipboardUrlEvent,
  CookiesBrowser,
  DownloadRequest,
  DownloadTask,
  HistoryItem,
  SamLoadAPI,
  ToolStatus,
  UpdateYtDlpResult,
  VideoInfo,
  WindowAction,
} from '@shared/types';

const DEFAULT_FALLBACK_SETTINGS: AppSettings = {
  defaultOutputDir: 'C:\\Users\\Public\\Downloads\\SamLoad',
  language: 'ar',
  theme: 'system',
  maxConcurrentDownloads: 3,
  speedLimitKbps: 0,
  clipboardMonitor: true,
  cookiesBrowser: 'none',
  defaultMode: 'video',
  defaultVideoFormat: 'mp4',
  defaultAudioFormat: 'mp3',
  defaultQuality: 'best',
  embedThumbnail: true,
  embedMetadata: true,
  ytDlpPath: '',
  ffmpegPath: '',
};

const STORAGE_KEY = 'samload_browser_fallback_settings';

function loadFallbackSettings(): AppSettings {
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    if (!raw) return { ...DEFAULT_FALLBACK_SETTINGS };
    return { ...DEFAULT_FALLBACK_SETTINGS, ...(JSON.parse(raw) as Partial<AppSettings>) };
  } catch {
    return { ...DEFAULT_FALLBACK_SETTINGS };
  }
}

function saveFallbackSettings(settings: AppSettings): void {
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(settings));
  } catch {
    // Ignore storage errors in restricted contexts
  }
}

function createFallbackAPI(): SamLoadAPI {
  let settings = loadFallbackSettings();
  let queue: DownloadTask[] = [];
  let history: HistoryItem[] = [];

  const queueListeners = new Set<(tasks: DownloadTask[]) => void>();
  const taskListeners = new Set<(task: DownloadTask) => void>();
  const historyListeners = new Set<(items: HistoryItem[]) => void>();
  const clipboardListeners = new Set<(event: ClipboardUrlEvent) => void>();

  const emitQueue = () => {
    queueListeners.forEach((cb) => cb([...queue]));
  };

  const emitHistory = () => {
    historyListeners.forEach((cb) => cb([...history]));
  };

  return {
    async analyzeUrl(url: string, _cookiesBrowser?: CookiesBrowser): Promise<VideoInfo> {
      await new Promise((resolve) => setTimeout(resolve, 450));
      let host = 'web';
      try {
        host = new URL(url).hostname.replace(/^www\./, '');
      } catch {
        throw new Error('Invalid URL');
      }

      return {
        id: `preview-${Date.now()}`,
        url,
        webpageUrl: url,
        title: `Preview Video (${host})`,
        uploader: host,
        channel: host,
        duration: 245,
        thumbnail: '',
        extractor: host,
        extractorKey: host,
        viewCount: 124500,
        isLive: false,
        isPlaylist: false,
        availableHeights: [2160, 1440, 1080, 720, 480, 360],
        formats: [
          {
            formatId: '137',
            ext: 'mp4',
            resolution: '1920x1080',
            height: 1080,
            width: 1920,
            fps: 60,
            filesizeApprox: 84_500_000,
            hasVideo: true,
            hasAudio: false,
          },
          {
            formatId: '136',
            ext: 'mp4',
            resolution: '1280x720',
            height: 720,
            width: 1280,
            fps: 30,
            filesizeApprox: 42_100_000,
            hasVideo: true,
            hasAudio: false,
          },
          {
            formatId: '140',
            ext: 'm4a',
            resolution: 'audio only',
            abr: 128,
            filesizeApprox: 4_200_000,
            hasVideo: false,
            hasAudio: true,
          },
        ],
        subtitles: [
          { lang: 'ar', name: 'Arabic', isAuto: false },
          { lang: 'en', name: 'English', isAuto: false },
        ],
      };
    },

    async startDownload(request: DownloadRequest): Promise<DownloadTask> {
      const task: DownloadTask = {
        id: `task-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
        request,
        status: 'queued',
        progress: 0,
        createdAt: Date.now(),
      };
      queue = [task, ...queue];
      emitQueue();
      taskListeners.forEach((cb) => cb(task));
      return task;
    },

    async startBatchDownload(requests: DownloadRequest[]): Promise<DownloadTask[]> {
      const created: DownloadTask[] = requests.map((request, idx) => ({
        id: `batch-${Date.now()}-${idx}`,
        request,
        status: 'queued',
        progress: 0,
        createdAt: Date.now() + idx,
      }));
      queue = [...created, ...queue];
      emitQueue();
      return created;
    },

    async pauseDownload(taskId: string): Promise<boolean> {
      const target = queue.find((t) => t.id === taskId);
      if (!target) return false;
      target.status = 'paused';
      emitQueue();
      return true;
    },

    async resumeDownload(taskId: string): Promise<boolean> {
      const target = queue.find((t) => t.id === taskId);
      if (!target) return false;
      target.status = 'queued';
      emitQueue();
      return true;
    },

    async cancelDownload(taskId: string): Promise<boolean> {
      const target = queue.find((t) => t.id === taskId);
      if (!target) return false;
      target.status = 'cancelled';
      emitQueue();
      return true;
    },

    async retryDownload(taskId: string): Promise<DownloadTask | null> {
      const target = queue.find((t) => t.id === taskId);
      if (!target) return null;
      target.status = 'queued';
      target.progress = 0;
      target.error = undefined;
      emitQueue();
      return target;
    },

    async clearCompleted(): Promise<void> {
      queue = queue.filter(
        (t) => t.status !== 'completed' && t.status !== 'cancelled' && t.status !== 'failed',
      );
      emitQueue();
    },

    async getQueue(): Promise<DownloadTask[]> {
      return [...queue];
    },

    async getHistory(): Promise<HistoryItem[]> {
      return [...history];
    },

    async deleteHistoryItem(id: string): Promise<boolean> {
      const before = history.length;
      history = history.filter((item) => item.id !== id);
      emitHistory();
      return history.length !== before;
    },

    async clearHistory(): Promise<void> {
      history = [];
      emitHistory();
    },

    async openFile(_filePath: string): Promise<boolean> {
      return false;
    },

    async openFolder(_targetPath: string): Promise<boolean> {
      return false;
    },

    async selectFolder(defaultPath?: string): Promise<string | null> {
      return defaultPath ?? settings.defaultOutputDir;
    },

    async getSettings(): Promise<AppSettings> {
      return { ...settings };
    },

    async updateSettings(partial: Partial<AppSettings>): Promise<AppSettings> {
      settings = { ...settings, ...partial };
      saveFallbackSettings(settings);
      return { ...settings };
    },

    async getToolStatus(): Promise<ToolStatus> {
      return {
        ytDlpFound: false,
        ffmpegFound: false,
        ytDlpVersion: null,
        ffmpegVersion: null,
      };
    },

    async updateYtDlp(): Promise<UpdateYtDlpResult> {
      return {
        success: false,
        message: 'Desktop runtime required to update yt-dlp.',
        version: null,
      };
    },

    async readClipboard(): Promise<string> {
      try {
        if (navigator.clipboard && navigator.clipboard.readText) {
          return await navigator.clipboard.readText();
        }
      } catch {
        // Ignore permission errors
      }
      return '';
    },

    async windowControl(_action: WindowAction): Promise<void> {
      // No-op in standalone browser preview
    },

    onDownloadUpdate(callback: (task: DownloadTask) => void): () => void {
      taskListeners.add(callback);
      return () => taskListeners.delete(callback);
    },

    onQueueSync(callback: (tasks: DownloadTask[]) => void): () => void {
      queueListeners.add(callback);
      return () => queueListeners.delete(callback);
    },

    onHistoryUpdate(callback: (items: HistoryItem[]) => void): () => void {
      historyListeners.add(callback);
      return () => historyListeners.delete(callback);
    },

    onClipboardUrl(callback: (event: ClipboardUrlEvent) => void): () => void {
      clipboardListeners.add(callback);
      return () => clipboardListeners.delete(callback);
    },
  };
}

let cachedFallback: SamLoadAPI | null = null;

export function isElectronRuntime(): boolean {
  return typeof window !== 'undefined' && typeof window.samload !== 'undefined';
}

export function getApi(): SamLoadAPI {
  if (typeof window !== 'undefined' && window.samload) {
    return window.samload;
  }
  if (!cachedFallback) {
    cachedFallback = createFallbackAPI();
  }
  return cachedFallback;
}
