import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { AnimatePresence, MotionConfig, motion } from 'framer-motion';
import { AlertCircle, CheckCircle2, Info, X } from 'lucide-react';
import type {
  AppSettings,
  ClipboardUrlEvent,
  DownloadRequest,
  DownloadTask,
  HistoryItem,
  ToolStatus,
  WindowAction,
} from '@shared/types';
import { getTranslations } from '@shared/i18n';
import { getApi } from '@/lib/api';
import { TitleBar } from '@/components/TitleBar';
import { Sidebar, type NavTab } from '@/components/Sidebar';
import { ClipboardToast } from '@/components/ClipboardToast';
import { HomePage } from '@/pages/HomePage';
import { QueuePage } from '@/pages/QueuePage';
import { HistoryPage } from '@/pages/HistoryPage';
import { SettingsPage } from '@/pages/SettingsPage';

interface ToastItem {
  id: number;
  type: 'success' | 'error' | 'info';
  message: string;
}

const THEME_CACHE_KEY = 'samload-theme-pref';

function readCachedTheme(): AppSettings['theme'] {
  try {
    const raw = localStorage.getItem(THEME_CACHE_KEY);
    if (raw === 'light' || raw === 'dark' || raw === 'system') {
      return raw;
    }
  } catch {
    // Ignore storage errors
  }
  return 'system';
}

const INITIAL_SETTINGS: AppSettings = {
  defaultOutputDir: '',
  language: 'ar',
  theme: readCachedTheme(),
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

const PAGE_TRANSITION = {
  type: 'spring' as const,
  stiffness: 360,
  damping: 32,
  mass: 0.82,
};

export const App: React.FC = () => {
  const api = useMemo(() => getApi(), []);

  const [activeTab, setActiveTab] = useState<NavTab>('home');
  const [settings, setSettings] = useState<AppSettings>(INITIAL_SETTINGS);
  const [systemPrefersDark, setSystemPrefersDark] = useState<boolean>(() =>
    typeof window !== 'undefined' && window.matchMedia
      ? window.matchMedia('(prefers-color-scheme: dark)').matches
      : false,
  );
  const [queue, setQueue] = useState<DownloadTask[]>([]);
  const [history, setHistory] = useState<HistoryItem[]>([]);
  const [toolStatus, setToolStatus] = useState<ToolStatus | null>(null);
  const [clipboardEvent, setClipboardEvent] = useState<ClipboardUrlEvent | null>(null);
  const [pendingUrl, setPendingUrl] = useState<{
    url: string;
    autoAnalyze: boolean;
    seq: number;
  } | null>(null);
  const [toasts, setToasts] = useState<ToastItem[]>([]);
  const toastIdRef = useRef(1);
  const pendingSeqRef = useRef(1);

  const t = useMemo(() => getTranslations(settings.language), [settings.language]);

  const resolvedTheme: 'light' | 'dark' = useMemo(() => {
    if (settings.theme === 'system') {
      return systemPrefersDark ? 'dark' : 'light';
    }
    return settings.theme;
  }, [settings.theme, systemPrefersDark]);

  const notify = useCallback((type: 'success' | 'error' | 'info', message: string) => {
    const id = toastIdRef.current++;
    setToasts((prev) => [...prev.slice(-3), { id, type, message }]);
    window.setTimeout(() => {
      setToasts((prev) => prev.filter((item) => item.id !== id));
    }, 3400);
  }, []);

  // Listen to OS color scheme changes
  useEffect(() => {
    if (typeof window === 'undefined' || !window.matchMedia) return;
    const media = window.matchMedia('(prefers-color-scheme: dark)');
    const onChange = (e: MediaQueryListEvent) => setSystemPrefersDark(e.matches);
    media.addEventListener('change', onChange);
    return () => media.removeEventListener('change', onChange);
  }, []);

  // Sync theme class on <html> and cache preference for flicker-free startup
  useEffect(() => {
    const root = document.documentElement;
    if (resolvedTheme === 'dark') {
      root.classList.add('dark');
    } else {
      root.classList.remove('dark');
    }
    try {
      localStorage.setItem(THEME_CACHE_KEY, settings.theme);
    } catch {
      // Ignore storage errors
    }
  }, [resolvedTheme, settings.theme]);

  // Sync language & direction on <html>
  useEffect(() => {
    const root = document.documentElement;
    root.lang = settings.language;
    root.dir = settings.language === 'ar' ? 'rtl' : 'ltr';
  }, [settings.language]);

  const refreshTools = useCallback(async () => {
    try {
      const status = await api.getToolStatus();
      setToolStatus(status);
    } catch {
      // Ignore
    }
  }, [api]);

  // Initial load & IPC subscriptions
  useEffect(() => {
    let mounted = true;

    const bootstrap = async () => {
      try {
        // Load instant local state first so settings/theme apply immediately
        // without blocking on yt-dlp/ffmpeg version checks.
        const [loadedSettings, loadedQueue, loadedHistory] = await Promise.all([
          api.getSettings(),
          api.getQueue(),
          api.getHistory(),
        ]);
        if (!mounted) return;
        setSettings(loadedSettings);
        setQueue(loadedQueue);
        setHistory(loadedHistory);
      } catch {
        // Ignore bootstrap errors in fallback
      }
    };

    const bootstrapTools = async () => {
      try {
        const loadedTools = await api.getToolStatus();
        if (!mounted) return;
        setToolStatus(loadedTools);
      } catch {
        // Ignore tool status errors in fallback
      }
    };

    void bootstrap();
    void bootstrapTools();

    const unsubDownload = api.onDownloadUpdate((updatedTask) => {
      setQueue((prev) => {
        const idx = prev.findIndex((item) => item.id === updatedTask.id);
        if (idx === -1) return [updatedTask, ...prev];
        const next = [...prev];
        next[idx] = updatedTask;
        return next;
      });
    });

    const unsubQueue = api.onQueueSync((tasks) => {
      setQueue(tasks);
    });

    const unsubHistory = api.onHistoryUpdate((items) => {
      setHistory(items);
    });

    const unsubClipboard = api.onClipboardUrl((event) => {
      setClipboardEvent(event);
    });

    return () => {
      mounted = false;
      unsubDownload();
      unsubQueue();
      unsubHistory();
      unsubClipboard();
    };
  }, [api]);

  const handleUpdateSettings = useCallback(
    async (partial: Partial<AppSettings>) => {
      const updated = await api.updateSettings(partial);
      setSettings(updated);
    },
    [api],
  );

  const handleToggleTheme = () => {
    const nextTheme = resolvedTheme === 'dark' ? 'light' : 'dark';
    void handleUpdateSettings({ theme: nextTheme });
  };

  const handleToggleLanguage = () => {
    const nextLang = settings.language === 'ar' ? 'en' : 'ar';
    void handleUpdateSettings({ language: nextLang });
  };

  const handleWindowControl = (action: WindowAction) => {
    void api.windowControl(action);
  };

  const handleStartDownload = async (request: DownloadRequest) => {
    try {
      await api.startDownload(request);
    } catch (err) {
      const msg = err instanceof Error && err.message ? err.message : t.errors.downloadFailed;
      notify('error', msg);
      throw err;
    }
  };

  const handleStartBatchDownload = async (requests: DownloadRequest[]) => {
    try {
      await api.startBatchDownload(requests);
    } catch (err) {
      const msg = err instanceof Error && err.message ? err.message : t.errors.downloadFailed;
      notify('error', msg);
      throw err;
    }
  };

  const handleOpenFile = async (filePath: string) => {
    const ok = await api.openFile(filePath);
    if (!ok) {
      notify('error', t.errors.fileNotFound);
    }
  };

  const handleOpenFolder = async (targetPath: string) => {
    const ok = await api.openFolder(targetPath);
    if (!ok) {
      notify('error', t.errors.folderNotFound);
    }
  };

  const handleClipboardAnalyze = (url: string) => {
    setClipboardEvent(null);
    setPendingUrl({ url, autoAnalyze: true, seq: pendingSeqRef.current++ });
    setActiveTab('home');
  };

  const handleClipboardQuickDownload = async (url: string) => {
    setClipboardEvent(null);
    const format =
      settings.defaultMode === 'audio' ? settings.defaultAudioFormat : settings.defaultVideoFormat;
    await handleStartDownload({
      url,
      mode: settings.defaultMode,
      quality: settings.defaultQuality || 'best',
      format,
      outputDir: settings.defaultOutputDir,
      embedThumbnail: settings.embedThumbnail,
      embedMetadata: settings.embedMetadata,
      cookiesBrowser: settings.cookiesBrowser,
    });
    setActiveTab('queue');
  };

  const handleRedownload = (url: string) => {
    setPendingUrl({ url, autoAnalyze: true, seq: pendingSeqRef.current++ });
    setActiveTab('home');
  };

  const activeQueueCount = useMemo(
    () =>
      queue.filter(
        (item) =>
          item.status === 'queued' ||
          item.status === 'fetching' ||
          item.status === 'downloading' ||
          item.status === 'merging' ||
          item.status === 'paused',
      ).length,
    [queue],
  );

  return (
    <MotionConfig reducedMotion="user">
      <div className="relative h-screen w-screen flex flex-col text-[var(--ink-primary)] overflow-hidden">
        {/* Ambient Liquid Glass Refraction Backdrop */}
        <div className="ambient-backdrop" aria-hidden="true" />

        {/* Foreground Shell */}
        <div className="relative z-10 flex-1 flex flex-col min-h-0 overflow-hidden">
          {/* Minimalist Liquid Glass Titlebar */}
          <TitleBar
            t={t}
            language={settings.language}
            resolvedTheme={resolvedTheme}
            onToggleTheme={handleToggleTheme}
            onToggleLanguage={handleToggleLanguage}
            onWindowControl={handleWindowControl}
          />

          {/* Main Workspace: Floating Rail + Content Viewport */}
          <div className="flex-1 flex min-h-0 overflow-hidden">
            <Sidebar
              t={t}
              activeTab={activeTab}
              onSelectTab={setActiveTab}
              activeQueueCount={activeQueueCount}
              historyCount={history.length}
              toolStatus={toolStatus}
            />

            <main className="flex-1 overflow-y-auto px-6 py-4">
              <AnimatePresence mode="wait">
                <motion.div
                  key={activeTab}
                  initial={{ opacity: 0, y: 10, scale: 0.992, filter: 'blur(4px)' }}
                  animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
                  exit={{ opacity: 0, y: -6, scale: 0.995, filter: 'blur(3px)' }}
                  transition={PAGE_TRANSITION}
                  className="min-h-full"
                >
                  {activeTab === 'home' && (
                    <HomePage
                      t={t}
                      language={settings.language}
                      settings={settings}
                      recentHistory={history}
                      pendingUrl={pendingUrl}
                      onConsumePendingUrl={() => setPendingUrl(null)}
                      onStartDownload={handleStartDownload}
                      onStartBatchDownload={handleStartBatchDownload}
                      onNavigateQueue={() => setActiveTab('queue')}
                      onNavigateHistory={() => setActiveTab('history')}
                      onNotify={notify}
                    />
                  )}

                  {activeTab === 'queue' && (
                    <QueuePage
                      t={t}
                      tasks={queue}
                      onPause={(id) => void api.pauseDownload(id)}
                      onResume={(id) => void api.resumeDownload(id)}
                      onCancel={(id) => void api.cancelDownload(id)}
                      onRetry={(id) => void api.retryDownload(id)}
                      onClearCompleted={() => void api.clearCompleted()}
                      onOpenFile={(path) => void handleOpenFile(path)}
                      onOpenFolder={(path) => void handleOpenFolder(path)}
                      onGoToHome={() => setActiveTab('home')}
                    />
                  )}

                  {activeTab === 'history' && (
                    <HistoryPage
                      t={t}
                      language={settings.language}
                      items={history}
                      onOpenFile={(path) => void handleOpenFile(path)}
                      onOpenFolder={(path) => void handleOpenFolder(path)}
                      onRedownload={handleRedownload}
                      onDeleteItem={(id) => void api.deleteHistoryItem(id)}
                      onClearAll={() => void api.clearHistory()}
                      onNotify={notify}
                    />
                  )}

                  {activeTab === 'settings' && (
                    <SettingsPage
                      t={t}
                      settings={settings}
                      toolStatus={toolStatus}
                      onUpdateSettings={handleUpdateSettings}
                      onRefreshTools={refreshTools}
                      onNotify={notify}
                    />
                  )}
                </motion.div>
              </AnimatePresence>
            </main>
          </div>
        </div>

        {/* Clipboard Detection Floating Liquid Glass Capsule */}
        <ClipboardToast
          event={clipboardEvent}
          t={t}
          onAnalyze={handleClipboardAnalyze}
          onQuickDownload={(u) => void handleClipboardQuickDownload(u)}
          onDismiss={() => setClipboardEvent(null)}
        />

        {/* General Toast Stack */}
        <div className="fixed top-16 end-5 z-50 flex flex-col gap-2 w-80 max-w-[calc(100vw-2rem)] pointer-events-none">
          <AnimatePresence>
            {toasts.map((toast) => (
              <motion.div
                key={toast.id}
                initial={{ opacity: 0, y: -10, scale: 0.95 }}
                animate={{ opacity: 1, y: 0, scale: 1 }}
                exit={{ opacity: 0, y: -8, scale: 0.95 }}
                transition={{ type: 'spring', stiffness: 420, damping: 30 }}
                className="pointer-events-auto liquid-glass-card rounded-full px-4 py-2.5 flex items-center gap-2.5 text-[12.5px] font-medium"
              >
                {toast.type === 'success' && (
                  <CheckCircle2 className="w-4 h-4 text-emerald-500 shrink-0" />
                )}
                {toast.type === 'error' && (
                  <AlertCircle className="w-4 h-4 text-rose-500 shrink-0" />
                )}
                {toast.type === 'info' && (
                  <Info className="w-4 h-4 text-[#007AFF] dark:text-[#0A84FF] shrink-0" />
                )}
                <span className="flex-1 text-[var(--ink-primary)] leading-snug">
                  {toast.message}
                </span>
                <button
                  type="button"
                  onClick={() => setToasts((prev) => prev.filter((i) => i.id !== toast.id))}
                  className="w-5 h-5 rounded-full flex items-center justify-center text-[var(--ink-secondary)] hover:text-[var(--ink-primary)] hover:bg-black/[0.06] dark:hover:bg-white/[0.1] transition-colors cursor-pointer"
                >
                  <X className="w-3.5 h-3.5" />
                </button>
              </motion.div>
            ))}
          </AnimatePresence>
        </div>
      </div>
    </MotionConfig>
  );
};

export default App;
