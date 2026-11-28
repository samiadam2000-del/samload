import React, { useEffect, useMemo, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  AlertCircle,
  Check,
  ChevronDown,
  ClipboardPaste,
  Clock,
  Download,
  Eye,
  Film,
  FolderOpen,
  Globe,
  ListChecks,
  ListPlus,
  Loader2,
  Music,
  Radio,
  Scissors,
  Search,
  Sparkles,
  Subtitles,
  User,
  Video,
  X,
  Zap,
} from 'lucide-react';
import type {
  AppLanguage,
  AppSettings,
  AudioFormat,
  DownloadFormat,
  DownloadMode,
  DownloadRequest,
  HistoryItem,
  VideoFormat,
  VideoInfo,
} from '@shared/types';
import type { TranslationDictionary } from '@shared/i18n';
import { getApi } from '@/lib/api';
import {
  estimateBestAudioSize,
  estimateQualitySize,
  formatBytes,
  formatCompactNumber,
  formatDuration,
  isValidHttpUrl,
  parseTimeToSeconds,
} from '@/lib/format';

interface HomePageProps {
  t: TranslationDictionary;
  language: AppLanguage;
  settings: AppSettings;
  recentHistory: HistoryItem[];
  pendingUrl: { url: string; autoAnalyze: boolean; seq: number } | null;
  onConsumePendingUrl: () => void;
  onStartDownload: (request: DownloadRequest) => Promise<void>;
  onStartBatchDownload: (requests: DownloadRequest[]) => Promise<void>;
  onNavigateQueue: () => void;
  onNavigateHistory: () => void;
  onNotify: (type: 'success' | 'error' | 'info', message: string) => void;
}

const VIDEO_FORMATS: VideoFormat[] = ['mp4', 'mkv', 'webm'];
const AUDIO_FORMATS: AudioFormat[] = ['mp3', 'm4a', 'wav'];
const SUPPORTED_PLATFORMS = [
  'YouTube',
  'TikTok',
  'Instagram',
  'X',
  'Facebook',
  'Vimeo',
  'SoundCloud',
  'Twitch',
  '+1000',
];

const MORPH_SPRING = {
  type: 'spring' as const,
  stiffness: 380,
  damping: 30,
};

interface LiquidCheckboxProps {
  checked: boolean;
  onChange: (checked: boolean) => void;
  label?: React.ReactNode;
  disabled?: boolean;
  className?: string;
}

const LiquidCheckbox: React.FC<LiquidCheckboxProps> = ({
  checked,
  onChange,
  label,
  disabled = false,
  className = '',
}) => (
  <button
    type="button"
    role="checkbox"
    aria-checked={checked}
    disabled={disabled}
    onClick={() => !disabled && onChange(!checked)}
    className={`inline-flex items-center gap-2.5 text-start transition-opacity cursor-pointer disabled:opacity-45 disabled:cursor-not-allowed ${className}`}
  >
    <span
      className={`w-5 h-5 rounded-full flex items-center justify-center shrink-0 transition-all duration-200 ${
        checked
          ? 'bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] border border-white/25 text-white shadow-[0_2px_10px_rgba(0,122,255,0.42),inset_0_1px_1px_rgba(255,255,255,0.4)]'
          : 'bg-black/[0.04] dark:bg-white/[0.06] border border-black/[0.14] dark:border-white/[0.16]'
      }`}
    >
      <AnimatePresence initial={false}>
        {checked && (
          <motion.span
            initial={{ scale: 0.4, opacity: 0 }}
            animate={{ scale: 1, opacity: 1 }}
            exit={{ scale: 0.4, opacity: 0 }}
            transition={{ type: 'spring', stiffness: 500, damping: 28 }}
          >
            <Check className="w-3 h-3 stroke-[3]" />
          </motion.span>
        )}
      </AnimatePresence>
    </span>
    {label && (
      <span className="text-[12.5px] font-medium text-neutral-700 dark:text-[#E5E5EA]">
        {label}
      </span>
    )}
  </button>
);

export const HomePage: React.FC<HomePageProps> = ({
  t,
  language,
  settings,
  recentHistory,
  pendingUrl,
  onConsumePendingUrl,
  onStartDownload,
  onStartBatchDownload,
  onNavigateQueue,
  onNavigateHistory,
  onNotify,
}) => {
  const api = getApi();

  // URL & Analysis state
  const [url, setUrl] = useState('');
  const [isAnalyzing, setIsAnalyzing] = useState(false);
  const [analyzeError, setAnalyzeError] = useState<string | null>(null);
  const [videoInfo, setVideoInfo] = useState<VideoInfo | null>(null);

  // Download configuration state
  const [mode, setMode] = useState<DownloadMode>(settings.defaultMode);
  const [videoFormat, setVideoFormat] = useState<VideoFormat>(settings.defaultVideoFormat);
  const [audioFormat, setAudioFormat] = useState<AudioFormat>(settings.defaultAudioFormat);
  const [quality, setQuality] = useState<string>(settings.defaultQuality || 'best');
  const [outputDir, setOutputDir] = useState<string>(settings.defaultOutputDir);
  const [embedThumbnail, setEmbedThumbnail] = useState<boolean>(settings.embedThumbnail);
  const [embedMetadata, setEmbedMetadata] = useState<boolean>(settings.embedMetadata);

  // Subtitles & Clip state
  const [subtitleLang, setSubtitleLang] = useState<string>('');
  const [embedSubtitles, setEmbedSubtitles] = useState<boolean>(false);
  const [clipOpen, setClipOpen] = useState<boolean>(false);
  const [clipEnabled, setClipEnabled] = useState<boolean>(false);
  const [clipStart, setClipStart] = useState<string>('');
  const [clipEnd, setClipEnd] = useState<string>('');

  // Playlist selection state
  const [selectedPlaylistIndices, setSelectedPlaylistIndices] = useState<number[]>([]);

  // Batch modal state
  const [batchOpen, setBatchOpen] = useState(false);
  const [batchUrlsText, setBatchUrlsText] = useState('');
  const [batchMode, setBatchMode] = useState<DownloadMode>(settings.defaultMode);
  const [batchFormat, setBatchFormat] = useState<DownloadFormat>(
    settings.defaultMode === 'audio' ? settings.defaultAudioFormat : settings.defaultVideoFormat,
  );
  const [batchQuality, setBatchQuality] = useState<string>(settings.defaultQuality || 'best');
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Sync defaults when settings load/change
  useEffect(() => {
    if (!videoInfo) {
      setMode(settings.defaultMode);
      setVideoFormat(settings.defaultVideoFormat);
      setAudioFormat(settings.defaultAudioFormat);
      setQuality(settings.defaultQuality || 'best');
      setOutputDir(settings.defaultOutputDir);
      setEmbedThumbnail(settings.embedThumbnail);
      setEmbedMetadata(settings.embedMetadata);
    }
  }, [settings, videoInfo]);

  const handleAnalyze = async (targetUrl?: string) => {
    const raw = (targetUrl ?? url).trim();
    if (!isValidHttpUrl(raw)) {
      setAnalyzeError(t.errors.invalidUrl);
      return;
    }

    setAnalyzeError(null);
    setIsAnalyzing(true);
    setVideoInfo(null);

    try {
      const info = await api.analyzeUrl(raw, settings.cookiesBrowser);
      setVideoInfo(info);
      setVideoFormat(settings.defaultVideoFormat);
      setAudioFormat(settings.defaultAudioFormat);
      setOutputDir(settings.defaultOutputDir);
      setEmbedThumbnail(settings.embedThumbnail);
      setEmbedMetadata(settings.embedMetadata);
      setSubtitleLang('');
      setEmbedSubtitles(false);
      setClipEnabled(false);
      setClipOpen(false);
      setClipStart('');
      setClipEnd('');

      if (
        settings.defaultQuality &&
        settings.defaultQuality !== 'best' &&
        info.availableHeights.includes(Number(settings.defaultQuality))
      ) {
        setQuality(settings.defaultQuality);
      } else {
        setQuality('best');
      }

      if (info.isPlaylist && info.entries && info.entries.length > 0) {
        setSelectedPlaylistIndices(info.entries.map((e) => e.index));
      } else {
        setSelectedPlaylistIndices([]);
      }
    } catch (err) {
      const message = err instanceof Error && err.message ? err.message : t.errors.analyzeFailed;
      setAnalyzeError(message);
    } finally {
      setIsAnalyzing(false);
    }
  };

  // Handle incoming URL from ClipboardToast or History re-download
  useEffect(() => {
    if (!pendingUrl) return;
    setUrl(pendingUrl.url);
    if (pendingUrl.autoAnalyze) {
      void handleAnalyze(pendingUrl.url);
    }
    onConsumePendingUrl();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pendingUrl?.seq]);

  const handlePaste = async () => {
    try {
      const text = (await api.readClipboard()).trim();
      if (!text) {
        onNotify('info', t.errors.clipboardEmpty);
        return;
      }
      setUrl(text);
      setAnalyzeError(null);
    } catch {
      onNotify('error', t.errors.clipboardEmpty);
    }
  };

  const handleQuickDownload = async () => {
    const raw = url.trim();
    if (!isValidHttpUrl(raw)) {
      setAnalyzeError(t.errors.invalidUrl);
      return;
    }
    setAnalyzeError(null);
    setIsSubmitting(true);
    try {
      const format: DownloadFormat = mode === 'audio' ? audioFormat : videoFormat;
      await onStartDownload({
        url: raw,
        mode,
        quality: mode === 'audio' ? 'best' : settings.defaultQuality || 'best',
        format,
        outputDir: settings.defaultOutputDir,
        embedThumbnail: settings.embedThumbnail,
        embedMetadata: settings.embedMetadata,
        cookiesBrowser: settings.cookiesBrowser,
      });
      setUrl('');
      setVideoInfo(null);
      onNavigateQueue();
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleChooseFolder = async () => {
    const chosen = await api.selectFolder(outputDir || settings.defaultOutputDir);
    if (chosen) {
      setOutputDir(chosen);
    }
  };

  const clipRangeInvalid = useMemo(() => {
    if (!clipEnabled) return false;
    if (!clipStart.trim() && !clipEnd.trim()) return false;
    const s = clipStart.trim() ? parseTimeToSeconds(clipStart) : 0;
    const e = clipEnd.trim() ? parseTimeToSeconds(clipEnd) : null;
    if (s === null) return true;
    if (clipEnd.trim() && (e === null || e <= s)) return true;
    return false;
  }, [clipEnabled, clipStart, clipEnd]);

  const handleStartConfiguredDownload = async () => {
    if (!videoInfo) return;
    if (clipRangeInvalid) {
      onNotify('error', t.clip.invalidRange);
      return;
    }
    if (
      videoInfo.isPlaylist &&
      videoInfo.entries &&
      videoInfo.entries.length > 0 &&
      selectedPlaylistIndices.length === 0
    ) {
      onNotify('error', t.batch.noItemsSelected);
      return;
    }

    setIsSubmitting(true);
    try {
      const format: DownloadFormat = mode === 'audio' ? audioFormat : videoFormat;
      const playlistItems =
        videoInfo.isPlaylist &&
        videoInfo.entries &&
        videoInfo.entries.length > 0 &&
        selectedPlaylistIndices.length < videoInfo.entries.length
          ? [...selectedPlaylistIndices].sort((a, b) => a - b).join(',')
          : undefined;

      await onStartDownload({
        url: videoInfo.webpageUrl || videoInfo.url || url.trim(),
        mode,
        quality: mode === 'audio' ? 'best' : quality,
        format,
        outputDir: outputDir || settings.defaultOutputDir,
        embedThumbnail,
        embedMetadata,
        subtitleLang: mode === 'video' && subtitleLang ? subtitleLang : undefined,
        embedSubtitles: mode === 'video' && Boolean(subtitleLang) && embedSubtitles,
        clipStart: clipEnabled && clipStart.trim() ? clipStart.trim() : undefined,
        clipEnd: clipEnabled && clipEnd.trim() ? clipEnd.trim() : undefined,
        playlistItems,
        cookiesBrowser: settings.cookiesBrowser,
        title: videoInfo.title,
        thumbnail: videoInfo.thumbnail,
        uploader: videoInfo.uploader || videoInfo.channel,
        duration: videoInfo.duration,
        extractor: videoInfo.extractor || videoInfo.extractorKey,
      });
      onNavigateQueue();
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleOpenBatchModal = () => {
    setBatchMode(mode);
    setBatchFormat(mode === 'audio' ? settings.defaultAudioFormat : settings.defaultVideoFormat);
    setBatchQuality(settings.defaultQuality || 'best');
    setBatchOpen(true);
  };

  const handleStartBatch = async () => {
    const lines = batchUrlsText
      .split(/\r?\n/)
      .map((l) => l.trim())
      .filter((l) => isValidHttpUrl(l));

    if (lines.length === 0) {
      onNotify('error', t.batch.noUrlsEntered);
      return;
    }

    setIsSubmitting(true);
    try {
      const requests: DownloadRequest[] = lines.map((lineUrl) => ({
        url: lineUrl,
        mode: batchMode,
        quality: batchMode === 'audio' ? 'best' : batchQuality,
        format: batchFormat,
        outputDir: settings.defaultOutputDir,
        embedThumbnail: settings.embedThumbnail,
        embedMetadata: settings.embedMetadata,
        cookiesBrowser: settings.cookiesBrowser,
      }));
      await onStartBatchDownload(requests);
      setBatchUrlsText('');
      setBatchOpen(false);
      onNavigateQueue();
    } finally {
      setIsSubmitting(false);
    }
  };

  const qualityOptions = useMemo(() => {
    if (!videoInfo) return [];
    const heights = [...videoInfo.availableHeights].sort((a, b) => b - a);
    const bestSize = estimateQualitySize(videoInfo.formats);
    const list: Array<{ value: string; label: string; sizeText?: string }> = [
      {
        value: 'best',
        label: t.preview.bestQuality,
        sizeText: bestSize ? `~${formatBytes(bestSize)}` : undefined,
      },
    ];
    for (const h of heights) {
      const est = estimateQualitySize(videoInfo.formats, h);
      const tag = h >= 2160 ? '4K' : h >= 1440 ? '2K' : h >= 1080 ? 'FHD' : h >= 720 ? 'HD' : '';
      list.push({
        value: String(h),
        label: tag ? `${h}p ${tag}` : `${h}p`,
        sizeText: est ? `~${formatBytes(est)}` : undefined,
      });
    }
    return list;
  }, [videoInfo, t.preview.bestQuality]);

  const audioSizeEstimate = useMemo(() => {
    if (!videoInfo) return undefined;
    return estimateBestAudioSize(videoInfo.formats);
  }, [videoInfo]);

  const togglePlaylistItem = (idx: number) => {
    setSelectedPlaylistIndices((prev) =>
      prev.includes(idx) ? prev.filter((i) => i !== idx) : [...prev, idx],
    );
  };

  const activeHeroTab = batchOpen ? 'batch' : mode;

  return (
    <div className="max-w-5xl mx-auto pb-10">
      <AnimatePresence mode="wait">
        {/* HERO / IDLE STATE */}
        {!videoInfo && !isAnalyzing && (
          <motion.div
            key="hero-state"
            initial={{ opacity: 0, y: 14, scale: 0.985 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: -10, scale: 0.985 }}
            transition={MORPH_SPRING}
            className="space-y-6 pt-2 sm:pt-5"
          >
            {/* Centered Hero Liquid-Glass Card */}
            <section className="liquid-glass-card rounded-[32px] max-w-2xl mx-auto p-4 sm:p-6">
              {/* Inner Dashed Frosted Dropzone */}
              <div className="rounded-[24px] border border-dashed border-black/[0.11] dark:border-white/[0.14] bg-black/[0.015] dark:bg-white/[0.02] px-5 py-7 sm:px-8 sm:py-9 flex flex-col items-center text-center space-y-5">
                {/* Glowing Liquid Drop Orb Centerpiece */}
                <motion.div
                  initial={{ scale: 0.9, opacity: 0 }}
                  animate={{ scale: 1, opacity: 1 }}
                  transition={{ ...MORPH_SPRING, delay: 0.04 }}
                  className="liquid-drop-orb w-16 h-16 rounded-full flex items-center justify-center shrink-0"
                >
                  <Download className="w-7 h-7 text-white drop-shadow-[0_2px_6px_rgba(0,0,0,0.22)]" />
                </motion.div>

                {/* Crisp Heading & Subtitle */}
                <div className="space-y-1.5 max-w-lg">
                  <h1 className="text-[24px] sm:text-[26px] font-bold tracking-tight text-neutral-900 dark:text-[#F5F5F7]">
                    {t.home.title}
                  </h1>
                  <p className="text-[13.5px] leading-relaxed text-neutral-500 dark:text-[#8E8E93]">
                    {t.home.subtitle}
                  </p>
                </div>

                {/* Morphing Quick-Mode Segmented Pills */}
                <div className="liquid-pill rounded-full p-1 inline-flex items-center gap-1">
                  {(
                    [
                      { id: 'video', label: t.preview.videoMode, icon: Video },
                      { id: 'audio', label: t.preview.audioMode, icon: Music },
                      { id: 'batch', label: t.home.batchButton, icon: ListPlus },
                    ] as const
                  ).map((item) => {
                    const Icon = item.icon;
                    const active = activeHeroTab === item.id;
                    return (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => {
                          if (item.id === 'batch') {
                            handleOpenBatchModal();
                          } else {
                            setMode(item.id);
                          }
                        }}
                        className={`relative h-9 px-4 rounded-full text-[12.5px] font-semibold inline-flex items-center gap-1.5 transition-colors cursor-pointer ${
                          active
                            ? 'text-white'
                            : 'text-neutral-600 dark:text-[#A1A1AA] hover:text-neutral-900 dark:hover:text-[#F5F5F7]'
                        }`}
                      >
                        {active && (
                          <motion.span
                            layoutId="home-mode-morph"
                            transition={MORPH_SPRING}
                            className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_12px_rgba(0,122,255,0.38),inset_0_1px_0_rgba(255,255,255,0.35)]"
                          />
                        )}
                        <Icon className="w-3.5 h-3.5 relative z-10" />
                        <span className="relative z-10">{item.label}</span>
                      </button>
                    );
                  })}
                </div>

                {/* Pill-shaped RTL-safe URL Input Bar */}
                <div className="w-full space-y-3">
                  <div className="liquid-input w-full h-12 rounded-full flex items-center gap-2 px-4 pe-1.5">
                    <Globe className="w-4 h-4 text-neutral-400 dark:text-[#8E8E93] shrink-0 pointer-events-none" />
                    <input
                      type="url"
                      dir="auto"
                      value={url}
                      onChange={(e) => {
                        setUrl(e.target.value);
                        if (analyzeError) setAnalyzeError(null);
                      }}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' && !isAnalyzing) {
                          void handleAnalyze();
                        }
                      }}
                      placeholder={t.home.urlPlaceholder}
                      className="flex-1 min-w-0 h-full bg-transparent border-0 text-[13.5px] text-neutral-900 dark:text-[#F5F5F7] placeholder:text-neutral-400 dark:placeholder:text-[#6E6E73] focus:outline-none"
                    />
                    <div className="flex items-center gap-1.5 shrink-0">
                      {url && (
                        <button
                          type="button"
                          onClick={() => {
                            setUrl('');
                            setAnalyzeError(null);
                          }}
                          title={t.home.clearUrl}
                          aria-label={t.home.clearUrl}
                          className="h-8 w-8 rounded-full flex items-center justify-center text-neutral-400 hover:text-neutral-800 dark:hover:text-[#F5F5F7] hover:bg-black/[0.06] dark:hover:bg-white/[0.08] transition-colors cursor-pointer"
                        >
                          <X className="w-3.5 h-3.5" />
                        </button>
                      )}
                      <button
                        type="button"
                        onClick={handlePaste}
                        className="liquid-btn-secondary h-9 px-3.5 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 cursor-pointer"
                      >
                        <ClipboardPaste className="w-3.5 h-3.5 text-[#007AFF] dark:text-[#0A84FF]" />
                        {t.home.paste}
                      </button>
                    </div>
                  </div>

                  {/* Error Banner */}
                  <AnimatePresence>
                    {analyzeError && (
                      <motion.div
                        initial={{ opacity: 0, y: -4 }}
                        animate={{ opacity: 1, y: 0 }}
                        exit={{ opacity: 0, y: -4 }}
                        className="flex items-center justify-center gap-2 px-4 py-2.5 rounded-2xl bg-rose-500/10 border border-rose-500/25 text-rose-600 dark:text-rose-300 text-[12.5px] text-start"
                      >
                        <AlertCircle className="w-4 h-4 shrink-0" />
                        <span className="leading-relaxed">{analyzeError}</span>
                      </motion.div>
                    )}
                  </AnimatePresence>

                  {/* Primary Analyze CTA + Quick Download */}
                  <div className="flex flex-wrap items-center justify-center gap-2.5 pt-1">
                    <button
                      type="button"
                      disabled={isAnalyzing || !url.trim()}
                      onClick={() => void handleAnalyze()}
                      className="liquid-btn-primary h-11 px-7 rounded-full text-[13.5px] font-semibold inline-flex items-center justify-center gap-2 disabled:opacity-45 disabled:cursor-not-allowed cursor-pointer"
                    >
                      <Search className="w-4 h-4" />
                      {t.home.analyze}
                    </button>

                    <button
                      type="button"
                      disabled={isAnalyzing || isSubmitting || !url.trim()}
                      onClick={() => void handleQuickDownload()}
                      className="liquid-btn-secondary h-11 px-5 rounded-full text-[13px] font-semibold inline-flex items-center justify-center gap-1.5 disabled:opacity-45 disabled:cursor-not-allowed cursor-pointer"
                    >
                      <Zap className="w-4 h-4 text-[#007AFF] dark:text-[#0A84FF]" />
                      {t.home.quickDownload}
                    </button>
                  </div>
                </div>

                {/* Supported Platforms Pills */}
                <div className="flex flex-wrap items-center justify-center gap-1.5 pt-2">
                  {SUPPORTED_PLATFORMS.map((site) => (
                    <span
                      key={site}
                      className="px-3 py-1 rounded-full bg-black/[0.035] dark:bg-white/[0.045] border border-black/[0.06] dark:border-white/[0.07] text-[11px] font-medium text-neutral-500 dark:text-[#8E8E93]"
                    >
                      {site}
                    </span>
                  ))}
                </div>
              </div>
            </section>

            {/* Recent Downloads Compact Glass Card */}
            {recentHistory.length > 0 && (
              <section className="liquid-glass-card rounded-[28px] max-w-2xl mx-auto p-5 space-y-3.5">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="text-[14px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
                    {t.home.recentDownloads}
                  </h2>
                  <button
                    type="button"
                    onClick={onNavigateHistory}
                    className="h-7 px-3 rounded-full text-[12px] font-semibold text-[#007AFF] dark:text-[#0A84FF] hover:bg-[#007AFF]/10 transition-colors cursor-pointer"
                  >
                    {t.home.viewAll}
                  </button>
                </div>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                  {recentHistory.slice(0, 4).map((item) => (
                    <div
                      key={item.id}
                      className="flex items-center gap-3 p-2.5 rounded-[20px] bg-black/[0.025] dark:bg-white/[0.035] border border-black/[0.05] dark:border-white/[0.06]"
                    >
                      <div className="w-16 h-10 rounded-xl overflow-hidden bg-black/[0.06] dark:bg-white/[0.06] shrink-0 flex items-center justify-center">
                        {item.thumbnail ? (
                          <img
                            src={item.thumbnail}
                            alt={item.title}
                            className="w-full h-full object-cover"
                          />
                        ) : item.mode === 'audio' ? (
                          <Music className="w-4 h-4 text-neutral-400" />
                        ) : (
                          <Film className="w-4 h-4 text-neutral-400" />
                        )}
                      </div>
                      <div className="min-w-0 flex-1">
                        <p className="text-[12.5px] font-semibold text-neutral-800 dark:text-[#F5F5F7] truncate">
                          {item.title}
                        </p>
                        <div className="flex items-center gap-2 mt-1 text-[11px] text-neutral-500 dark:text-[#8E8E93] tabular">
                          <span className="px-2 py-0.5 rounded-full bg-[#007AFF]/12 text-[#007AFF] dark:text-[#0A84FF] uppercase font-bold text-[10px]">
                            {item.format}
                          </span>
                          {item.fileSize ? <span>{formatBytes(item.fileSize)}</span> : null}
                        </div>
                      </div>
                    </div>
                  ))}
                </div>
              </section>
            )}
          </motion.div>
        )}

        {/* LOADING SKELETON DURING ANALYSIS */}
        {isAnalyzing && (
          <motion.section
            key="analyzing-state"
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={MORPH_SPRING}
            className="liquid-glass-card rounded-[32px] p-6 space-y-5"
          >
            <div className="flex items-center gap-2.5 text-[13.5px] font-semibold text-[#007AFF] dark:text-[#0A84FF]">
              <Loader2 className="w-4 h-4 animate-spin" />
              <span>{t.home.analyzing}</span>
            </div>
            <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
              <div className="lg:col-span-5 space-y-3">
                <div className="aspect-video rounded-2xl skeleton-shimmer" />
                <div className="h-5 w-4/5 rounded-full skeleton-shimmer" />
                <div className="h-4 w-2/5 rounded-full skeleton-shimmer" />
              </div>
              <div className="lg:col-span-7 space-y-4">
                <div className="h-11 w-full rounded-full skeleton-shimmer" />
                <div className="flex flex-wrap gap-2">
                  <div className="h-9 w-28 rounded-full skeleton-shimmer" />
                  <div className="h-9 w-24 rounded-full skeleton-shimmer" />
                  <div className="h-9 w-24 rounded-full skeleton-shimmer" />
                  <div className="h-9 w-20 rounded-full skeleton-shimmer" />
                </div>
                <div className="grid grid-cols-3 gap-2">
                  <div className="h-10 rounded-full skeleton-shimmer" />
                  <div className="h-10 rounded-full skeleton-shimmer" />
                  <div className="h-10 rounded-full skeleton-shimmer" />
                </div>
                <div className="h-11 w-full rounded-full skeleton-shimmer" />
              </div>
            </div>
          </motion.section>
        )}

        {/* ANALYZED STATE: SAAS LIQUID GLASS WORKSPACE */}
        {videoInfo && !isAnalyzing && (
          <motion.div
            key="analyzed-state"
            layout
            initial={{ opacity: 0, y: 14, scale: 0.985 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: -10, scale: 0.985 }}
            transition={MORPH_SPRING}
            className="space-y-4"
          >
            {/* Compact Top URL Bar for quick re-analyze or batch */}
            <div className="liquid-glass-card rounded-full p-1.5 ps-4 flex items-center gap-2">
              <Globe className="w-4 h-4 text-neutral-400 dark:text-[#8E8E93] shrink-0" />
              <input
                type="url"
                dir="auto"
                value={url}
                onChange={(e) => {
                  setUrl(e.target.value);
                  if (analyzeError) setAnalyzeError(null);
                }}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' && !isAnalyzing) {
                    void handleAnalyze();
                  }
                }}
                placeholder={t.home.urlPlaceholder}
                className="flex-1 min-w-0 h-9 bg-transparent border-0 text-[13px] text-neutral-900 dark:text-[#F5F5F7] placeholder:text-neutral-400 dark:placeholder:text-[#6E6E73] focus:outline-none"
              />
              <div className="flex items-center gap-1.5 shrink-0">
                <button
                  type="button"
                  onClick={handlePaste}
                  className="liquid-btn-secondary h-8.5 px-3 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 cursor-pointer"
                >
                  <ClipboardPaste className="w-3.5 h-3.5 text-[#007AFF] dark:text-[#0A84FF]" />
                  <span className="hidden sm:inline">{t.home.paste}</span>
                </button>
                <button
                  type="button"
                  disabled={!url.trim()}
                  onClick={() => void handleAnalyze()}
                  className="liquid-btn-primary h-8.5 px-4 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 disabled:opacity-45 cursor-pointer"
                >
                  <Search className="w-3.5 h-3.5" />
                  <span>{t.home.analyze}</span>
                </button>
                <button
                  type="button"
                  onClick={handleOpenBatchModal}
                  title={t.home.batchButton}
                  className="liquid-btn-secondary h-8.5 w-8.5 rounded-full inline-flex items-center justify-center cursor-pointer"
                >
                  <ListPlus className="w-3.5 h-3.5 text-[#007AFF] dark:text-[#0A84FF]" />
                </button>
              </div>
            </div>

            {analyzeError && (
              <div className="flex items-center gap-2 px-4 py-2.5 rounded-2xl bg-rose-500/10 border border-rose-500/25 text-rose-600 dark:text-rose-300 text-[12.5px]">
                <AlertCircle className="w-4 h-4 shrink-0" />
                <span>{analyzeError}</span>
              </div>
            )}

            {/* Main Media Preview & Options Glass Card */}
            <section className="liquid-glass-card rounded-[32px] overflow-hidden">
              {/* Preview Top Header */}
              <div className="px-5 py-3.5 border-b border-black/[0.06] dark:border-white/[0.07] flex items-center justify-between gap-3 bg-black/[0.015] dark:bg-white/[0.02]">
                <div className="flex flex-wrap items-center gap-2 min-w-0">
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-[#007AFF]/12 dark:bg-[#0A84FF]/15 text-[#007AFF] dark:text-[#0A84FF] text-[12px] font-semibold">
                    <Sparkles className="w-3.5 h-3.5 shrink-0" />
                    <span className="truncate">
                      {videoInfo.extractor || videoInfo.extractorKey || t.preview.source}
                    </span>
                  </span>
                  {videoInfo.isLive && (
                    <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-rose-500/15 text-rose-600 dark:text-rose-300 text-[11px] font-semibold">
                      <Radio className="w-3 h-3" />
                      {t.preview.liveBadge}
                    </span>
                  )}
                  {videoInfo.isPlaylist && (
                    <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-[#007AFF]/15 text-[#007AFF] dark:text-[#0A84FF] text-[11px] font-semibold tabular">
                      <ListChecks className="w-3 h-3" />
                      {t.preview.playlistBadge}
                      {videoInfo.playlistCount ? ` (${videoInfo.playlistCount})` : ''}
                    </span>
                  )}
                </div>
                <button
                  type="button"
                  onClick={() => setVideoInfo(null)}
                  title={t.preview.closePreview}
                  aria-label={t.preview.closePreview}
                  className="h-8 w-8 rounded-full flex items-center justify-center text-neutral-400 hover:text-neutral-900 dark:hover:text-[#F5F5F7] hover:bg-black/[0.06] dark:hover:bg-white/[0.08] transition-colors cursor-pointer"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>

              <div className="p-5 sm:p-6 space-y-5">
                <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
                  {/* Left: Rounded Media Preview Card */}
                  <div className="lg:col-span-5 space-y-3.5">
                    <div className="relative aspect-video rounded-2xl overflow-hidden bg-black/[0.06] dark:bg-black/40 border border-black/[0.07] dark:border-white/[0.09]">
                      {videoInfo.thumbnail ? (
                        <img
                          src={videoInfo.thumbnail}
                          alt={videoInfo.title}
                          className="w-full h-full object-cover"
                        />
                      ) : (
                        <div className="w-full h-full flex items-center justify-center text-neutral-400 dark:text-[#6E6E73]">
                          <Film className="w-10 h-10" />
                        </div>
                      )}
                      {videoInfo.duration !== undefined && videoInfo.duration > 0 && (
                        <span className="tabular absolute bottom-2.5 end-2.5 px-2.5 py-0.5 rounded-full bg-black/75 text-white text-[11.5px] font-semibold backdrop-blur-md">
                          {formatDuration(videoInfo.duration)}
                        </span>
                      )}
                    </div>

                    <div className="space-y-2">
                      <h2 className="text-[16px] font-bold leading-snug text-neutral-900 dark:text-[#F5F5F7] line-clamp-2">
                        {videoInfo.title}
                      </h2>
                      <div className="flex flex-wrap items-center gap-1.5 text-[11.5px] text-neutral-600 dark:text-[#A1A1AA]">
                        {(videoInfo.uploader || videoInfo.channel) && (
                          <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-black/[0.04] dark:bg-white/[0.05]">
                            <User className="w-3 h-3 text-[#007AFF] dark:text-[#0A84FF]" />
                            {videoInfo.uploader || videoInfo.channel}
                          </span>
                        )}
                        {videoInfo.viewCount !== undefined && videoInfo.viewCount > 0 && (
                          <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-black/[0.04] dark:bg-white/[0.05] tabular">
                            <Eye className="w-3 h-3" />
                            {formatCompactNumber(videoInfo.viewCount, language)}
                          </span>
                        )}
                        {videoInfo.duration !== undefined && videoInfo.duration > 0 && (
                          <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-black/[0.04] dark:bg-white/[0.05] tabular">
                            <Clock className="w-3 h-3" />
                            {formatDuration(videoInfo.duration)}
                          </span>
                        )}
                      </div>
                    </div>
                  </div>

                  {/* Right: Download Options */}
                  <div className="lg:col-span-7 space-y-4">
                    {/* Morphing Video / Audio Segmented Control */}
                    <div className="liquid-pill rounded-full p-1 grid grid-cols-2 gap-1">
                      {(
                        [
                          { id: 'video', label: t.preview.videoMode, icon: Video },
                          { id: 'audio', label: t.preview.audioMode, icon: Music },
                        ] as const
                      ).map((opt) => {
                        const Icon = opt.icon;
                        const active = mode === opt.id;
                        return (
                          <button
                            key={opt.id}
                            type="button"
                            onClick={() => setMode(opt.id)}
                            className={`relative h-9.5 rounded-full text-[13px] font-semibold inline-flex items-center justify-center gap-2 transition-colors cursor-pointer ${
                              active
                                ? 'text-white'
                                : 'text-neutral-600 dark:text-[#A1A1AA] hover:text-neutral-900 dark:hover:text-[#F5F5F7]'
                            }`}
                          >
                            {active && (
                              <motion.span
                                layoutId="media-type-morph"
                                transition={MORPH_SPRING}
                                className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_12px_rgba(0,122,255,0.38),inset_0_1px_0_rgba(255,255,255,0.35)]"
                              />
                            )}
                            <Icon className="w-4 h-4 relative z-10" />
                            <span className="relative z-10">{opt.label}</span>
                          </button>
                        );
                      })}
                    </div>

                    {/* Quality Chips with Morphing Active State */}
                    <div className="space-y-2">
                      <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA]">
                        {t.preview.quality}
                      </label>
                      {mode === 'video' ? (
                        <div className="flex flex-wrap gap-1.5">
                          {qualityOptions.map((opt) => {
                            const active = quality === opt.value;
                            return (
                              <button
                                key={opt.value}
                                type="button"
                                onClick={() => setQuality(opt.value)}
                                className={`relative h-9 px-3.5 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 tabular transition-colors cursor-pointer ${
                                  active
                                    ? 'text-white'
                                    : 'bg-black/[0.035] dark:bg-white/[0.05] border border-black/[0.07] dark:border-white/[0.08] text-neutral-700 dark:text-[#D1D1D6] hover:border-[#007AFF]/40'
                                }`}
                              >
                                {active && (
                                  <motion.span
                                    layoutId="quality-chip-morph"
                                    transition={MORPH_SPRING}
                                    className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_10px_rgba(0,122,255,0.35)]"
                                  />
                                )}
                                <span className="relative z-10">{opt.label}</span>
                                {opt.sizeText && (
                                  <span
                                    className={`relative z-10 text-[10.5px] ${
                                      active
                                        ? 'text-white/80'
                                        : 'text-neutral-400 dark:text-[#8E8E93]'
                                    }`}
                                  >
                                    {opt.sizeText}
                                  </span>
                                )}
                              </button>
                            );
                          })}
                        </div>
                      ) : (
                        <div className="h-10 px-4 rounded-full bg-black/[0.035] dark:bg-white/[0.05] border border-black/[0.07] dark:border-white/[0.08] text-[12.5px] text-neutral-700 dark:text-[#E5E5EA] flex items-center justify-between tabular">
                          <span className="font-semibold">{t.preview.bestQuality}</span>
                          {audioSizeEstimate && (
                            <span className="text-[11.5px] text-neutral-500 dark:text-[#8E8E93]">
                              ~{formatBytes(audioSizeEstimate)}
                            </span>
                          )}
                        </div>
                      )}
                    </div>

                    {/* Container Format Morphing Pill Chips */}
                    <div className="space-y-2">
                      <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA]">
                        {t.preview.format}
                      </label>
                      <div className="liquid-pill rounded-full p-1 grid grid-cols-3 gap-1">
                        {(mode === 'video' ? VIDEO_FORMATS : AUDIO_FORMATS).map((fmt) => {
                          const active = mode === 'video' ? videoFormat === fmt : audioFormat === fmt;
                          return (
                            <button
                              key={fmt}
                              type="button"
                              onClick={() =>
                                mode === 'video'
                                  ? setVideoFormat(fmt as VideoFormat)
                                  : setAudioFormat(fmt as AudioFormat)
                              }
                              className={`relative h-8.5 rounded-full text-[12px] font-bold uppercase tracking-wide transition-colors cursor-pointer ${
                                active
                                  ? 'text-white'
                                  : 'text-neutral-600 dark:text-[#A1A1AA] hover:text-neutral-900 dark:hover:text-[#F5F5F7]'
                              }`}
                            >
                              {active && (
                                <motion.span
                                  layoutId="format-chip-morph"
                                  transition={MORPH_SPRING}
                                  className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_10px_rgba(0,122,255,0.35)]"
                                />
                              )}
                              <span className="relative z-10">{fmt}</span>
                            </button>
                          );
                        })}
                      </div>
                    </div>

                    {/* Output Folder */}
                    <div className="space-y-1.5">
                      <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA]">
                        {t.preview.outputFolder}
                      </label>
                      <div className="flex items-center gap-2">
                        <div
                          dir="ltr"
                          className="liquid-input flex-1 h-10 px-4 rounded-full text-[12px] text-neutral-600 dark:text-[#D1D1D6] flex items-center truncate font-mono"
                          title={outputDir}
                        >
                          {outputDir}
                        </div>
                        <button
                          type="button"
                          onClick={handleChooseFolder}
                          className="liquid-btn-secondary h-10 px-4 rounded-full text-[12.5px] font-semibold inline-flex items-center gap-1.5 shrink-0 cursor-pointer"
                        >
                          <FolderOpen className="w-4 h-4 text-[#007AFF] dark:text-[#0A84FF]" />
                          {t.preview.changeFolder}
                        </button>
                      </div>
                    </div>

                    {/* Subtitles (Video mode only) */}
                    {mode === 'video' && (
                      <div className="p-4 rounded-[24px] bg-black/[0.025] dark:bg-white/[0.03] border border-black/[0.06] dark:border-white/[0.07] space-y-3">
                        <div className="flex items-center justify-between gap-2">
                          <span className="inline-flex items-center gap-1.5 text-[12.5px] font-semibold text-neutral-800 dark:text-[#F5F5F7]">
                            <Subtitles className="w-4 h-4 text-[#007AFF] dark:text-[#0A84FF]" />
                            {t.subtitles.title}
                          </span>
                          {videoInfo.subtitles.length === 0 && (
                            <span className="text-[11.5px] text-neutral-400 dark:text-[#8E8E93]">
                              {t.subtitles.noSubtitlesAvailable}
                            </span>
                          )}
                        </div>

                        {videoInfo.subtitles.length > 0 && (
                          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 items-center">
                            <select
                              value={subtitleLang}
                              onChange={(e) => setSubtitleLang(e.target.value)}
                              className="liquid-input h-9.5 px-3.5 rounded-full text-[12.5px] text-neutral-800 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] focus:outline-none"
                            >
                              <option value="">{t.subtitles.none}</option>
                              <option value="all">{t.subtitles.allLanguages}</option>
                              {videoInfo.subtitles.map((sub) => (
                                <option
                                  key={`${sub.lang}-${sub.isAuto ? 'auto' : 'man'}`}
                                  value={sub.lang}
                                >
                                  {sub.name} ({sub.lang})
                                  {sub.isAuto ? ` — ${t.subtitles.autoGenerated}` : ''}
                                </option>
                              ))}
                            </select>

                            <LiquidCheckbox
                              checked={embedSubtitles}
                              disabled={!subtitleLang}
                              onChange={setEmbedSubtitles}
                              label={t.subtitles.embedInVideo}
                            />
                          </div>
                        )}
                      </div>
                    )}

                    {/* Circular Rounded Checkboxes: Embed Thumbnail & Metadata */}
                    <div className="flex flex-wrap items-center gap-5 pt-1">
                      <LiquidCheckbox
                        checked={embedThumbnail}
                        onChange={setEmbedThumbnail}
                        label={t.preview.embedThumbnail}
                      />
                      <LiquidCheckbox
                        checked={embedMetadata}
                        onChange={setEmbedMetadata}
                        label={t.preview.embedMetadata}
                      />
                    </div>
                  </div>
                </div>

                {/* Collapsible Clip / Trim Section */}
                <div className="rounded-[24px] border border-black/[0.06] dark:border-white/[0.08] bg-black/[0.02] dark:bg-white/[0.02] overflow-hidden">
                  <button
                    type="button"
                    onClick={() => setClipOpen((v) => !v)}
                    className="w-full px-5 py-3.5 flex items-center justify-between text-[13px] font-semibold text-neutral-800 dark:text-[#F5F5F7] hover:bg-black/[0.02] dark:hover:bg-white/[0.03] transition-colors cursor-pointer"
                  >
                    <span className="inline-flex items-center gap-2">
                      <Scissors className="w-4 h-4 text-[#007AFF] dark:text-[#0A84FF]" />
                      {t.clip.title}
                      {clipEnabled && (
                        <span className="px-2.5 py-0.5 rounded-full text-[11px] bg-[#007AFF]/15 text-[#007AFF] dark:text-[#0A84FF] tabular">
                          {clipStart || '00:00:00'} → {clipEnd || formatDuration(videoInfo.duration)}
                        </span>
                      )}
                    </span>
                    <motion.span
                      animate={{ rotate: clipOpen ? 180 : 0 }}
                      transition={MORPH_SPRING}
                    >
                      <ChevronDown className="w-4 h-4 text-neutral-400" />
                    </motion.span>
                  </button>

                  <AnimatePresence initial={false}>
                    {clipOpen && (
                      <motion.div
                        initial={{ height: 0, opacity: 0 }}
                        animate={{ height: 'auto', opacity: 1 }}
                        exit={{ height: 0, opacity: 0 }}
                        transition={{ duration: 0.22, ease: 'easeInOut' }}
                        className="overflow-hidden"
                      >
                        <div className="p-5 pt-3.5 space-y-3.5 border-t border-black/[0.06] dark:border-white/[0.07]">
                          <LiquidCheckbox
                            checked={clipEnabled}
                            onChange={setClipEnabled}
                            label={t.clip.enable}
                          />

                          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                            <div>
                              <label className="block text-[11.5px] font-medium text-neutral-500 dark:text-[#8E8E93] mb-1.5">
                                {t.clip.startTime}
                              </label>
                              <input
                                type="text"
                                dir="ltr"
                                disabled={!clipEnabled}
                                value={clipStart}
                                onChange={(e) => setClipStart(e.target.value)}
                                placeholder={t.clip.placeholderStart}
                                className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] disabled:opacity-45 tabular font-mono focus:outline-none"
                              />
                            </div>
                            <div>
                              <label className="block text-[11.5px] font-medium text-neutral-500 dark:text-[#8E8E93] mb-1.5">
                                {t.clip.endTime}
                              </label>
                              <input
                                type="text"
                                dir="ltr"
                                disabled={!clipEnabled}
                                value={clipEnd}
                                onChange={(e) => setClipEnd(e.target.value)}
                                placeholder={t.clip.placeholderEnd}
                                className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] disabled:opacity-45 tabular font-mono focus:outline-none"
                              />
                            </div>
                          </div>

                          <p className="text-[11.5px] text-neutral-500 dark:text-[#8E8E93]">
                            {t.clip.formatHint}
                          </p>
                          {clipRangeInvalid && (
                            <p className="text-[12px] font-medium text-rose-500 dark:text-rose-400">
                              {t.clip.invalidRange}
                            </p>
                          )}
                        </div>
                      </motion.div>
                    )}
                  </AnimatePresence>
                </div>

                {/* Playlist Item Selector */}
                {videoInfo.isPlaylist && videoInfo.entries && videoInfo.entries.length > 0 && (
                  <div className="rounded-[24px] border border-black/[0.06] dark:border-white/[0.08] bg-black/[0.02] dark:bg-white/[0.02] overflow-hidden">
                    <div className="px-5 py-3.5 border-b border-black/[0.06] dark:border-white/[0.07] flex flex-wrap items-center justify-between gap-2">
                      <div className="flex items-center gap-2 text-[13px] font-semibold text-neutral-800 dark:text-[#F5F5F7]">
                        <ListChecks className="w-4 h-4 text-[#007AFF] dark:text-[#0A84FF]" />
                        <span>{t.preview.selectPlaylistItems}</span>
                        <span className="tabular text-[11px] px-2.5 py-0.5 rounded-full bg-[#007AFF]/12 text-[#007AFF] dark:text-[#0A84FF]">
                          {selectedPlaylistIndices.length} / {videoInfo.entries.length}{' '}
                          {t.batch.selectedCount}
                        </span>
                      </div>
                      <div className="flex items-center gap-1.5 text-[12px]">
                        <button
                          type="button"
                          onClick={() =>
                            setSelectedPlaylistIndices(videoInfo.entries?.map((e) => e.index) ?? [])
                          }
                          className="h-7 px-3 rounded-full bg-[#007AFF]/10 text-[#007AFF] dark:text-[#0A84FF] font-semibold hover:bg-[#007AFF]/18 transition-colors cursor-pointer"
                        >
                          {t.batch.selectAll}
                        </button>
                        <button
                          type="button"
                          onClick={() => setSelectedPlaylistIndices([])}
                          className="h-7 px-3 rounded-full bg-black/[0.04] dark:bg-white/[0.06] text-neutral-600 dark:text-[#A1A1AA] font-medium hover:text-neutral-900 dark:hover:text-[#F5F5F7] transition-colors cursor-pointer"
                        >
                          {t.batch.deselectAll}
                        </button>
                      </div>
                    </div>

                    <div className="max-h-56 overflow-y-auto divide-y divide-black/[0.05] dark:divide-white/[0.05]">
                      {videoInfo.entries.map((entry) => {
                        const checked = selectedPlaylistIndices.includes(entry.index);
                        return (
                          <div
                            key={`${entry.id}-${entry.index}`}
                            onClick={() => togglePlaylistItem(entry.index)}
                            className="flex items-center gap-3 px-5 py-2.5 hover:bg-black/[0.03] dark:hover:bg-white/[0.035] transition-colors cursor-pointer"
                          >
                            <LiquidCheckbox
                              checked={checked}
                              onChange={() => togglePlaylistItem(entry.index)}
                            />
                            <span className="tabular text-[11.5px] font-semibold text-neutral-400 dark:text-[#8E8E93] w-6 shrink-0">
                              {entry.index}
                            </span>
                            <span className="text-[13px] text-neutral-800 dark:text-[#F5F5F7] truncate flex-1">
                              {entry.title}
                            </span>
                            {entry.duration !== undefined && entry.duration > 0 && (
                              <span className="tabular text-[11px] px-2 py-0.5 rounded-full bg-black/[0.04] dark:bg-white/[0.06] text-neutral-500 dark:text-[#8E8E93] shrink-0">
                                {formatDuration(entry.duration)}
                              </span>
                            )}
                          </div>
                        );
                      })}
                    </div>
                  </div>
                )}

                {/* Glossy Primary Start Download CTA */}
                <div className="flex items-center justify-end pt-1">
                  <button
                    type="button"
                    disabled={isSubmitting || clipRangeInvalid}
                    onClick={() => void handleStartConfiguredDownload()}
                    className="liquid-btn-primary w-full sm:w-auto min-w-[230px] h-11.5 px-7 rounded-full text-[14px] font-semibold inline-flex items-center justify-center gap-2 disabled:opacity-45 disabled:cursor-not-allowed cursor-pointer"
                  >
                    {isSubmitting ? (
                      <Loader2 className="w-4 h-4 animate-spin" />
                    ) : (
                      <Download className="w-4 h-4" />
                    )}
                    {t.preview.startDownload}
                  </button>
                </div>
              </div>
            </section>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Batch URLs Modal */}
      <AnimatePresence>
        {batchOpen && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/55 backdrop-blur-md"
          >
            <motion.div
              initial={{ opacity: 0, scale: 0.94, y: 12 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              exit={{ opacity: 0, scale: 0.94, y: 12 }}
              transition={MORPH_SPRING}
              className="w-full max-w-xl liquid-glass-card rounded-[32px] overflow-hidden"
            >
              <div className="px-6 py-4 border-b border-black/[0.07] dark:border-white/[0.08] flex items-center justify-between">
                <div className="flex items-center gap-2.5">
                  <span className="w-8 h-8 rounded-full bg-[#007AFF]/15 text-[#007AFF] dark:text-[#0A84FF] flex items-center justify-center">
                    <ListPlus className="w-4 h-4" />
                  </span>
                  <h3 className="text-[15.5px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
                    {t.batch.title}
                  </h3>
                </div>
                <button
                  type="button"
                  onClick={() => setBatchOpen(false)}
                  className="h-8 w-8 rounded-full flex items-center justify-center text-neutral-400 hover:text-neutral-900 dark:hover:text-[#F5F5F7] hover:bg-black/[0.06] dark:hover:bg-white/[0.08] cursor-pointer"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>

              <div className="p-6 space-y-4">
                <div>
                  <label className="block text-[12.5px] font-semibold text-neutral-700 dark:text-[#E5E5EA] mb-2">
                    {t.batch.urlsLabel}
                  </label>
                  <textarea
                    dir="ltr"
                    rows={5}
                    value={batchUrlsText}
                    onChange={(e) => setBatchUrlsText(e.target.value)}
                    placeholder={t.batch.urlsPlaceholder}
                    className="w-full p-4 rounded-3xl bg-black/[0.035] dark:bg-white/[0.05] border border-black/[0.08] dark:border-white/[0.1] text-[12.5px] text-neutral-900 dark:text-[#F5F5F7] font-mono focus:outline-none focus:ring-2 focus:ring-[#007AFF]/35 focus:border-[#007AFF] resize-none"
                  />
                </div>

                <div className="space-y-2.5">
                  <p className="text-[11.5px] font-semibold uppercase tracking-wider text-neutral-500 dark:text-[#8E8E93]">
                    {t.batch.commonSettings}
                  </p>
                  <div className="grid grid-cols-3 gap-2.5">
                    <select
                      value={batchMode}
                      onChange={(e) => {
                        const nextMode = e.target.value as DownloadMode;
                        setBatchMode(nextMode);
                        setBatchFormat(
                          nextMode === 'audio'
                            ? settings.defaultAudioFormat
                            : settings.defaultVideoFormat,
                        );
                      }}
                      className="liquid-input h-10 px-3.5 rounded-full text-[12.5px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] focus:outline-none"
                    >
                      <option value="video">{t.preview.videoMode}</option>
                      <option value="audio">{t.preview.audioMode}</option>
                    </select>

                    <select
                      value={batchFormat}
                      onChange={(e) => setBatchFormat(e.target.value as DownloadFormat)}
                      className="liquid-input h-10 px-3.5 rounded-full text-[12.5px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] uppercase focus:outline-none"
                    >
                      {(batchMode === 'video' ? VIDEO_FORMATS : AUDIO_FORMATS).map((f) => (
                        <option key={f} value={f}>
                          {f.toUpperCase()}
                        </option>
                      ))}
                    </select>

                    <select
                      value={batchQuality}
                      disabled={batchMode === 'audio'}
                      onChange={(e) => setBatchQuality(e.target.value)}
                      className="liquid-input h-10 px-3.5 rounded-full text-[12.5px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] disabled:opacity-45 focus:outline-none"
                    >
                      <option value="best">{t.preview.bestQuality}</option>
                      <option value="2160">2160p (4K)</option>
                      <option value="1440">1440p (2K)</option>
                      <option value="1080">1080p (FHD)</option>
                      <option value="720">720p (HD)</option>
                      <option value="480">480p</option>
                    </select>
                  </div>
                </div>
              </div>

              <div className="px-6 py-4 bg-black/[0.02] dark:bg-white/[0.02] border-t border-black/[0.07] dark:border-white/[0.08] flex items-center justify-end gap-2.5">
                <button
                  type="button"
                  onClick={() => setBatchOpen(false)}
                  className="liquid-btn-secondary h-10 px-5 rounded-full text-[13px] font-semibold cursor-pointer"
                >
                  {t.batch.cancel}
                </button>
                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={() => void handleStartBatch()}
                  className="liquid-btn-primary h-10 px-5 rounded-full text-[13px] font-semibold inline-flex items-center gap-1.5 disabled:opacity-45 cursor-pointer"
                >
                  <Check className="w-4 h-4" />
                  {t.batch.startBatch}
                </button>
              </div>
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
};
