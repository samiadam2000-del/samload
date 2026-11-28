export type DownloadMode = 'video' | 'audio';

export type VideoFormat = 'mp4' | 'mkv' | 'webm';
export type AudioFormat = 'mp3' | 'm4a' | 'wav';
export type DownloadFormat = VideoFormat | AudioFormat;

export type CookiesBrowser =
  | 'none'
  | 'chrome'
  | 'edge'
  | 'firefox'
  | 'brave'
  | 'opera'
  | 'vivaldi';

export type AppLanguage = 'ar' | 'en';
export type AppTheme = 'light' | 'dark' | 'system';

export type WindowAction =
  | 'minimize'
  | 'maximize'
  | 'unmaximize'
  | 'toggle-maximize'
  | 'close';

export type DownloadStatus =
  | 'queued'
  | 'fetching'
  | 'downloading'
  | 'merging'
  | 'paused'
  | 'completed'
  | 'failed'
  | 'cancelled';

export interface FormatOption {
  formatId: string;
  ext: string;
  resolution: string;
  height?: number;
  width?: number;
  fps?: number;
  vcodec?: string;
  acodec?: string;
  abr?: number;
  tbr?: number;
  filesize?: number;
  filesizeApprox?: number;
  formatNote?: string;
  hasVideo: boolean;
  hasAudio: boolean;
}

export interface SubtitleTrack {
  lang: string;
  name: string;
  ext?: string;
  isAuto: boolean;
}

export interface PlaylistEntry {
  index: number;
  id: string;
  title: string;
  url: string;
  duration?: number;
  thumbnail?: string;
  uploader?: string;
}

export interface VideoInfo {
  id: string;
  url: string;
  webpageUrl?: string;
  title: string;
  uploader?: string;
  channel?: string;
  duration?: number;
  thumbnail?: string;
  extractor?: string;
  extractorKey?: string;
  uploadDate?: string;
  viewCount?: number;
  description?: string;
  isLive?: boolean;
  isPlaylist: boolean;
  playlistCount?: number;
  playlistTitle?: string;
  entries?: PlaylistEntry[];
  formats: FormatOption[];
  subtitles: SubtitleTrack[];
  availableHeights: number[];
}

export interface DownloadRequest {
  url: string;
  mode: DownloadMode;
  quality: string;
  format: DownloadFormat;
  outputDir?: string;
  embedThumbnail?: boolean;
  embedMetadata?: boolean;
  subtitleLang?: string;
  embedSubtitles?: boolean;
  clipStart?: string;
  clipEnd?: string;
  playlistItems?: string;
  cookiesBrowser?: CookiesBrowser;
  title?: string;
  thumbnail?: string;
  uploader?: string;
  duration?: number;
  extractor?: string;
}

export interface DownloadTask {
  id: string;
  request: DownloadRequest;
  status: DownloadStatus;
  progress: number;
  speed?: string;
  downloadedBytes?: number;
  totalBytes?: number;
  eta?: string;
  filePath?: string;
  error?: string;
  createdAt: number;
  completedAt?: number;
}

export interface HistoryItem {
  id: string;
  url: string;
  title: string;
  thumbnail?: string;
  uploader?: string;
  extractor?: string;
  mode: DownloadMode;
  format: DownloadFormat;
  quality: string;
  filePath: string;
  fileSize?: number;
  duration?: number;
  completedAt: number;
}

export interface AppSettings {
  defaultOutputDir: string;
  language: AppLanguage;
  theme: AppTheme;
  maxConcurrentDownloads: number;
  speedLimitKbps: number;
  clipboardMonitor: boolean;
  cookiesBrowser: CookiesBrowser;
  defaultMode: DownloadMode;
  defaultVideoFormat: VideoFormat;
  defaultAudioFormat: AudioFormat;
  defaultQuality: string;
  embedThumbnail: boolean;
  embedMetadata: boolean;
  ytDlpPath: string;
  ffmpegPath: string;
}

export interface ToolStatus {
  ytDlpVersion: string | null;
  ffmpegVersion: string | null;
  ytDlpFound: boolean;
  ffmpegFound: boolean;
  ytDlpPath?: string;
  ffmpegPath?: string;
}

export interface ClipboardUrlEvent {
  url: string;
  detectedAt: number;
  site?: string;
}

export interface UpdateYtDlpResult {
  success: boolean;
  message: string;
  version?: string | null;
}

export const IPC_CHANNELS = {
  ANALYZE_URL: 'samload:analyze-url',
  START_DOWNLOAD: 'samload:start-download',
  START_BATCH_DOWNLOAD: 'samload:start-batch-download',
  PAUSE_DOWNLOAD: 'samload:pause-download',
  RESUME_DOWNLOAD: 'samload:resume-download',
  CANCEL_DOWNLOAD: 'samload:cancel-download',
  RETRY_DOWNLOAD: 'samload:retry-download',
  CLEAR_COMPLETED: 'samload:clear-completed',
  GET_QUEUE: 'samload:get-queue',
  GET_HISTORY: 'samload:get-history',
  DELETE_HISTORY_ITEM: 'samload:delete-history-item',
  CLEAR_HISTORY: 'samload:clear-history',
  OPEN_FILE: 'samload:open-file',
  OPEN_FOLDER: 'samload:open-folder',
  SELECT_FOLDER: 'samload:select-folder',
  GET_SETTINGS: 'samload:get-settings',
  UPDATE_SETTINGS: 'samload:update-settings',
  GET_TOOL_STATUS: 'samload:get-tool-status',
  UPDATE_YTDLP: 'samload:update-ytdlp',
  READ_CLIPBOARD: 'samload:read-clipboard',
  WINDOW_CONTROL: 'samload:window-control',
  EVENT_DOWNLOAD_UPDATE: 'samload:event:download-update',
  EVENT_QUEUE_SYNC: 'samload:event:queue-sync',
  EVENT_HISTORY_UPDATE: 'samload:event:history-update',
  EVENT_CLIPBOARD_URL: 'samload:event:clipboard-url',
} as const;

export interface SamLoadAPI {
  analyzeUrl(url: string, cookiesBrowser?: CookiesBrowser): Promise<VideoInfo>;
  startDownload(request: DownloadRequest): Promise<DownloadTask>;
  startBatchDownload(requests: DownloadRequest[]): Promise<DownloadTask[]>;
  pauseDownload(taskId: string): Promise<boolean>;
  resumeDownload(taskId: string): Promise<boolean>;
  cancelDownload(taskId: string): Promise<boolean>;
  retryDownload(taskId: string): Promise<DownloadTask | null>;
  clearCompleted(): Promise<void>;
  getQueue(): Promise<DownloadTask[]>;
  getHistory(): Promise<HistoryItem[]>;
  deleteHistoryItem(id: string): Promise<boolean>;
  clearHistory(): Promise<void>;
  openFile(filePath: string): Promise<boolean>;
  openFolder(targetPath: string): Promise<boolean>;
  selectFolder(defaultPath?: string): Promise<string | null>;
  getSettings(): Promise<AppSettings>;
  updateSettings(partial: Partial<AppSettings>): Promise<AppSettings>;
  getToolStatus(): Promise<ToolStatus>;
  updateYtDlp(): Promise<UpdateYtDlpResult>;
  readClipboard(): Promise<string>;
  windowControl(action: WindowAction): Promise<void>;
  onDownloadUpdate(callback: (task: DownloadTask) => void): () => void;
  onQueueSync(callback: (tasks: DownloadTask[]) => void): () => void;
  onHistoryUpdate(callback: (items: HistoryItem[]) => void): () => void;
  onClipboardUrl(callback: (event: ClipboardUrlEvent) => void): () => void;
}

declare global {
  interface Window {
    samload: SamLoadAPI;
  }
}
