import React, { useEffect, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  AlertCircle,
  Check,
  CheckCircle2,
  Cookie,
  Cpu,
  Download,
  FolderOpen,
  Languages,
  Loader2,
  Monitor,
  Moon,
  Palette,
  RefreshCw,
  Sliders,
  Sun,
} from 'lucide-react';
import type {
  AppLanguage,
  AppSettings,
  AppTheme,
  AudioFormat,
  CookiesBrowser,
  DownloadMode,
  ToolStatus,
  UpdateYtDlpResult,
  VideoFormat,
} from '@shared/types';
import type { TranslationDictionary } from '@shared/i18n';
import { getApi } from '@/lib/api';

interface SettingsPageProps {
  t: TranslationDictionary;
  settings: AppSettings;
  toolStatus: ToolStatus | null;
  onUpdateSettings: (partial: Partial<AppSettings>) => Promise<void>;
  onRefreshTools: () => Promise<void>;
  onNotify: (type: 'success' | 'error' | 'info', message: string) => void;
}

const BROWSERS: CookiesBrowser[] = [
  'none',
  'chrome',
  'edge',
  'firefox',
  'brave',
  'opera',
  'vivaldi',
];

const VIDEO_FORMATS: VideoFormat[] = ['mp4', 'mkv', 'webm'];
const AUDIO_FORMATS: AudioFormat[] = ['mp3', 'm4a', 'wav'];

const MORPH_SPRING = {
  type: 'spring' as const,
  stiffness: 380,
  damping: 30,
};

interface LiquidCheckboxProps {
  checked: boolean;
  onChange: (checked: boolean) => void;
  label: string;
}

const LiquidCheckbox: React.FC<LiquidCheckboxProps> = ({ checked, onChange, label }) => (
  <button
    type="button"
    role="checkbox"
    aria-checked={checked}
    onClick={() => onChange(!checked)}
    className="inline-flex items-center gap-2.5 text-start cursor-pointer"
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
    <span className="text-[13px] font-medium text-neutral-700 dark:text-[#E5E5EA]">{label}</span>
  </button>
);

export const SettingsPage: React.FC<SettingsPageProps> = ({
  t,
  settings,
  toolStatus,
  onUpdateSettings,
  onRefreshTools,
  onNotify,
}) => {
  const api = getApi();
  const [ytPathDraft, setYtPathDraft] = useState(settings.ytDlpPath);
  const [ffPathDraft, setFfPathDraft] = useState(settings.ffmpegPath);
  const [speedDraft, setSpeedDraft] = useState(String(settings.speedLimitKbps || 0));
  const [updatingYtDlp, setUpdatingYtDlp] = useState(false);
  const [refreshingTools, setRefreshingTools] = useState(false);
  const [updateResult, setUpdateResult] = useState<UpdateYtDlpResult | null>(null);

  useEffect(() => {
    setYtPathDraft(settings.ytDlpPath);
    setFfPathDraft(settings.ffmpegPath);
    setSpeedDraft(String(settings.speedLimitKbps || 0));
  }, [settings.ytDlpPath, settings.ffmpegPath, settings.speedLimitKbps]);

  const savePartial = async (partial: Partial<AppSettings>) => {
    await onUpdateSettings(partial);
    onNotify('success', t.settings.savedNotice);
  };

  const handleBrowseFolder = async () => {
    const chosen = await api.selectFolder(settings.defaultOutputDir);
    if (chosen) {
      await savePartial({ defaultOutputDir: chosen });
    }
  };

  const handleUpdateYtDlp = async () => {
    setUpdatingYtDlp(true);
    setUpdateResult(null);
    try {
      const res = await api.updateYtDlp();
      setUpdateResult(res);
      if (res.success) {
        onNotify('success', res.message || t.settings.savedNotice);
        await onRefreshTools();
      } else {
        onNotify('error', res.message || t.errors.updateFailed);
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : t.errors.updateFailed;
      setUpdateResult({ success: false, message: msg });
      onNotify('error', msg);
    } finally {
      setUpdatingYtDlp(false);
    }
  };

  const handleRefreshTools = async () => {
    setRefreshingTools(true);
    try {
      await onRefreshTools();
    } finally {
      setRefreshingTools(false);
    }
  };

  return (
    <div className="max-w-4xl mx-auto space-y-5 pb-10">
      {/* Header */}
      <div>
        <h1 className="text-[23px] font-bold tracking-tight text-neutral-900 dark:text-[#F5F5F7]">
          {t.settings.title}
        </h1>
        <p className="text-[13.5px] text-neutral-500 dark:text-[#8E8E93] mt-1">
          {t.settings.subtitle}
        </p>
      </div>

      {/* Appearance & Language */}
      <section className="liquid-glass-card rounded-[28px] p-5 sm:p-6 space-y-5">
        <div className="flex items-center gap-2.5 pb-3.5 border-b border-black/[0.06] dark:border-white/[0.08]">
          <span className="w-8 h-8 rounded-full bg-[#007AFF]/12 dark:bg-[#0A84FF]/15 text-[#007AFF] dark:text-[#0A84FF] flex items-center justify-center">
            <Palette className="w-4 h-4" />
          </span>
          <h2 className="text-[15px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
            {t.settings.generalSection}
          </h2>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
          {/* Morphing Theme Selector */}
          <div>
            <label className="block text-[12.5px] font-semibold text-neutral-700 dark:text-[#D1D1D6] mb-2">
              {t.settings.theme}
            </label>
            <div className="liquid-pill rounded-full p-1 grid grid-cols-3 gap-1">
              {(
                [
                  { id: 'light', label: t.settings.themeLight, icon: Sun },
                  { id: 'dark', label: t.settings.themeDark, icon: Moon },
                  { id: 'system', label: t.settings.themeSystem, icon: Monitor },
                ] as Array<{
                  id: AppTheme;
                  label: string;
                  icon: React.ComponentType<{ className?: string }>;
                }>
              ).map((opt) => {
                const Icon = opt.icon;
                const active = settings.theme === opt.id;
                return (
                  <button
                    key={opt.id}
                    type="button"
                    onClick={() => void savePartial({ theme: opt.id })}
                    className={`relative h-9 rounded-full text-[12.5px] font-semibold inline-flex items-center justify-center gap-1.5 transition-colors cursor-pointer ${
                      active
                        ? 'text-white'
                        : 'text-neutral-600 dark:text-[#A1A1AA] hover:text-neutral-900 dark:hover:text-[#F5F5F7]'
                    }`}
                  >
                    {active && (
                      <motion.span
                        layoutId="settings-theme-morph"
                        transition={MORPH_SPRING}
                        className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_10px_rgba(0,122,255,0.36),inset_0_1px_0_rgba(255,255,255,0.32)]"
                      />
                    )}
                    <Icon className="w-3.5 h-3.5 relative z-10" />
                    <span className="relative z-10">{opt.label}</span>
                  </button>
                );
              })}
            </div>
          </div>

          {/* Morphing Language Selector */}
          <div>
            <label className="block text-[12.5px] font-semibold text-neutral-700 dark:text-[#D1D1D6] mb-2">
              {t.settings.language}
            </label>
            <div className="liquid-pill rounded-full p-1 grid grid-cols-2 gap-1">
              {(
                [
                  { id: 'ar', label: t.settings.languageAr },
                  { id: 'en', label: t.settings.languageEn },
                ] as Array<{ id: AppLanguage; label: string }>
              ).map((opt) => {
                const active = settings.language === opt.id;
                return (
                  <button
                    key={opt.id}
                    type="button"
                    onClick={() => void savePartial({ language: opt.id })}
                    className={`relative h-9 rounded-full text-[12.5px] font-semibold inline-flex items-center justify-center gap-1.5 transition-colors cursor-pointer ${
                      active
                        ? 'text-white'
                        : 'text-neutral-600 dark:text-[#A1A1AA] hover:text-neutral-900 dark:hover:text-[#F5F5F7]'
                    }`}
                  >
                    {active && (
                      <motion.span
                        layoutId="settings-lang-morph"
                        transition={MORPH_SPRING}
                        className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_10px_rgba(0,122,255,0.36),inset_0_1px_0_rgba(255,255,255,0.32)]"
                      />
                    )}
                    <Languages className="w-3.5 h-3.5 relative z-10" />
                    <span className="relative z-10">{opt.label}</span>
                  </button>
                );
              })}
            </div>
          </div>
        </div>

        {/* Default Output Folder */}
        <div>
          <label className="block text-[12.5px] font-semibold text-neutral-700 dark:text-[#D1D1D6] mb-2">
            {t.settings.defaultOutputDir}
          </label>
          <div className="flex items-center gap-2">
            <div
              dir="ltr"
              className="liquid-input flex-1 h-10.5 px-4 rounded-full text-[12.5px] text-neutral-600 dark:text-[#D1D1D6] flex items-center truncate font-mono"
              title={settings.defaultOutputDir}
            >
              {settings.defaultOutputDir}
            </div>
            <button
              type="button"
              onClick={() => void handleBrowseFolder()}
              className="liquid-btn-secondary h-10.5 px-4.5 rounded-full text-[12.5px] font-semibold inline-flex items-center gap-1.5 shrink-0 cursor-pointer"
            >
              <FolderOpen className="w-4 h-4 text-[#007AFF] dark:text-[#0A84FF]" />
              {t.settings.browse}
            </button>
          </div>
        </div>

        {/* Clipboard Monitor Liquid Toggle */}
        <div className="flex items-center justify-between gap-4 pt-1">
          <div>
            <p className="text-[13.5px] font-semibold text-neutral-900 dark:text-[#F5F5F7]">
              {t.settings.clipboardMonitor}
            </p>
            <p className="text-[12px] text-neutral-500 dark:text-[#8E8E93] mt-0.5">
              {t.settings.clipboardMonitorHint}
            </p>
          </div>
          <button
            type="button"
            role="switch"
            aria-checked={settings.clipboardMonitor}
            onClick={() => void savePartial({ clipboardMonitor: !settings.clipboardMonitor })}
            className={`relative w-12 h-7 rounded-full p-1 flex items-center transition-colors shrink-0 cursor-pointer ${
              settings.clipboardMonitor
                ? 'bg-[#007AFF] justify-end shadow-[0_2px_12px_rgba(0,122,255,0.4)]'
                : 'bg-black/[0.14] dark:bg-white/[0.16] justify-start'
            }`}
          >
            <motion.span
              layout
              transition={MORPH_SPRING}
              className="w-5 h-5 rounded-full bg-white shadow-[0_2px_6px_rgba(0,0,0,0.22)]"
            />
          </button>
        </div>
      </section>

      {/* Download Defaults */}
      <section className="liquid-glass-card rounded-[28px] p-5 sm:p-6 space-y-5">
        <div className="flex items-center gap-2.5 pb-3.5 border-b border-black/[0.06] dark:border-white/[0.08]">
          <span className="w-8 h-8 rounded-full bg-[#007AFF]/12 dark:bg-[#0A84FF]/15 text-[#007AFF] dark:text-[#0A84FF] flex items-center justify-center">
            <Sliders className="w-4 h-4" />
          </span>
          <h2 className="text-[15px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
            {t.settings.downloadsSection}
          </h2>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
          <div>
            <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA] mb-1.5">
              {t.settings.defaultMode}
            </label>
            <select
              value={settings.defaultMode}
              onChange={(e) => void savePartial({ defaultMode: e.target.value as DownloadMode })}
              className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] focus:outline-none"
            >
              <option value="video">{t.preview.videoMode}</option>
              <option value="audio">{t.preview.audioMode}</option>
            </select>
          </div>

          <div>
            <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA] mb-1.5">
              {t.settings.defaultVideoFormat}
            </label>
            <select
              value={settings.defaultVideoFormat}
              onChange={(e) =>
                void savePartial({ defaultVideoFormat: e.target.value as VideoFormat })
              }
              className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] uppercase focus:outline-none"
            >
              {VIDEO_FORMATS.map((f) => (
                <option key={f} value={f}>
                  {f.toUpperCase()}
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA] mb-1.5">
              {t.settings.defaultAudioFormat}
            </label>
            <select
              value={settings.defaultAudioFormat}
              onChange={(e) =>
                void savePartial({ defaultAudioFormat: e.target.value as AudioFormat })
              }
              className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] uppercase focus:outline-none"
            >
              {AUDIO_FORMATS.map((f) => (
                <option key={f} value={f}>
                  {f.toUpperCase()}
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA] mb-1.5">
              {t.settings.defaultQuality}
            </label>
            <select
              value={settings.defaultQuality}
              onChange={(e) => void savePartial({ defaultQuality: e.target.value })}
              className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] focus:outline-none"
            >
              <option value="best">{t.preview.bestQuality}</option>
              <option value="2160">2160p (4K)</option>
              <option value="1440">1440p (2K)</option>
              <option value="1080">1080p (FHD)</option>
              <option value="720">720p (HD)</option>
              <option value="480">480p</option>
            </select>
          </div>

          <div>
            <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA] mb-1.5">
              {t.settings.maxConcurrent}
            </label>
            <select
              value={settings.maxConcurrentDownloads}
              onChange={(e) =>
                void savePartial({ maxConcurrentDownloads: Number(e.target.value) })
              }
              className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] bg-white/80 dark:bg-[#1C1C1F] tabular focus:outline-none"
            >
              {[1, 2, 3, 4, 5].map((n) => (
                <option key={n} value={n}>
                  {n}
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-[12px] font-semibold text-neutral-600 dark:text-[#A1A1AA] mb-1.5">
              {t.settings.speedLimit}
            </label>
            <input
              type="number"
              min={0}
              step={100}
              dir="ltr"
              value={speedDraft}
              onChange={(e) => setSpeedDraft(e.target.value)}
              onBlur={() => {
                const parsed = Math.max(0, Math.floor(Number(speedDraft) || 0));
                setSpeedDraft(String(parsed));
                if (parsed !== settings.speedLimitKbps) {
                  void savePartial({ speedLimitKbps: parsed });
                }
              }}
              className="liquid-input w-full h-10 px-4 rounded-full text-[13px] text-neutral-900 dark:text-[#F5F5F7] tabular focus:outline-none"
            />
            <p className="text-[11px] text-neutral-400 dark:text-[#8E8E93] mt-1.5 px-1">
              {t.settings.speedLimitHint}
            </p>
          </div>
        </div>

        {/* Circular Rounded Checkboxes */}
        <div className="flex flex-wrap items-center gap-6 pt-1">
          <LiquidCheckbox
            checked={settings.embedThumbnail}
            onChange={(checked) => void savePartial({ embedThumbnail: checked })}
            label={t.settings.embedThumbnail}
          />
          <LiquidCheckbox
            checked={settings.embedMetadata}
            onChange={(checked) => void savePartial({ embedMetadata: checked })}
            label={t.settings.embedMetadata}
          />
        </div>
      </section>

      {/* Browser Cookies Pill Selector */}
      <section className="liquid-glass-card rounded-[28px] p-5 sm:p-6 space-y-4">
        <div className="flex items-center gap-2.5 pb-3.5 border-b border-black/[0.06] dark:border-white/[0.08]">
          <span className="w-8 h-8 rounded-full bg-[#007AFF]/12 dark:bg-[#0A84FF]/15 text-[#007AFF] dark:text-[#0A84FF] flex items-center justify-center">
            <Cookie className="w-4 h-4" />
          </span>
          <h2 className="text-[15px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
            {t.settings.cookiesSection}
          </h2>
        </div>

        <div className="space-y-3">
          <label className="block text-[12.5px] font-semibold text-neutral-700 dark:text-[#D1D1D6]">
            {t.settings.cookiesBrowser}
          </label>
          <div className="flex flex-wrap gap-2">
            {BROWSERS.map((browser) => {
              const active = settings.cookiesBrowser === browser;
              return (
                <button
                  key={browser}
                  type="button"
                  onClick={() => void savePartial({ cookiesBrowser: browser })}
                  className={`relative h-9 px-4 rounded-full text-[12.5px] font-semibold transition-colors cursor-pointer ${
                    active
                      ? 'text-white'
                      : 'bg-black/[0.035] dark:bg-white/[0.05] border border-black/[0.07] dark:border-white/[0.08] text-neutral-700 dark:text-[#D1D1D6] hover:border-[#007AFF]/40'
                  }`}
                >
                  {active && (
                    <motion.span
                      layoutId="settings-browser-morph"
                      transition={MORPH_SPRING}
                      className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_10px_rgba(0,122,255,0.36)]"
                    />
                  )}
                  <span className="relative z-10">{t.settings.browsers[browser]}</span>
                </button>
              );
            })}
          </div>
          <p className="text-[12px] text-neutral-500 dark:text-[#8E8E93]">
            {t.settings.cookiesBrowserHint}
          </p>
        </div>
      </section>

      {/* Engines & Updates */}
      <section className="liquid-glass-card rounded-[28px] p-5 sm:p-6 space-y-5">
        <div className="flex flex-wrap items-center justify-between gap-3 pb-3.5 border-b border-black/[0.06] dark:border-white/[0.08]">
          <div className="flex items-center gap-2.5">
            <span className="w-8 h-8 rounded-full bg-[#007AFF]/12 dark:bg-[#0A84FF]/15 text-[#007AFF] dark:text-[#0A84FF] flex items-center justify-center">
              <Cpu className="w-4 h-4" />
            </span>
            <h2 className="text-[15px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
              {t.settings.toolsSection}
            </h2>
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              disabled={refreshingTools}
              onClick={() => void handleRefreshTools()}
              className="liquid-btn-secondary h-9 px-3.5 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 disabled:opacity-50 cursor-pointer"
            >
              <RefreshCw className={`w-3.5 h-3.5 ${refreshingTools ? 'animate-spin' : ''}`} />
              {t.settings.refreshTools}
            </button>
            <button
              type="button"
              disabled={updatingYtDlp}
              onClick={() => void handleUpdateYtDlp()}
              className="liquid-btn-primary h-9 px-4 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 disabled:opacity-55 cursor-pointer"
            >
              {updatingYtDlp ? (
                <Loader2 className="w-3.5 h-3.5 animate-spin" />
              ) : (
                <Download className="w-3.5 h-3.5" />
              )}
              {updatingYtDlp ? t.settings.updatingYtDlp : t.settings.updateYtDlp}
            </button>
          </div>
        </div>

        {/* Status Cards */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
          {/* yt-dlp card */}
          <div className="p-4 rounded-[24px] bg-black/[0.025] dark:bg-white/[0.03] border border-black/[0.06] dark:border-white/[0.07] space-y-2.5">
            <div className="flex items-center justify-between gap-2">
              <span className="text-[14px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
                {t.settings.ytDlpLabel}
              </span>
              <span
                className={`inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-semibold ${
                  toolStatus?.ytDlpFound
                    ? 'bg-emerald-500/12 text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300'
                    : 'bg-amber-500/12 text-amber-700 dark:bg-amber-500/15 dark:text-amber-300'
                }`}
              >
                {toolStatus?.ytDlpFound ? (
                  <CheckCircle2 className="w-3 h-3" />
                ) : (
                  <AlertCircle className="w-3 h-3" />
                )}
                {toolStatus?.ytDlpFound ? t.settings.toolFound : t.settings.toolMissing}
              </span>
            </div>
            <p className="text-[12px] text-neutral-500 dark:text-[#8E8E93] tabular">
              {t.settings.version}: {toolStatus?.ytDlpVersion || '—'}
            </p>
            <div>
              <label className="block text-[11px] font-medium text-neutral-500 dark:text-[#8E8E93] mb-1.5">
                {t.settings.customPath}
              </label>
              <input
                type="text"
                dir="ltr"
                value={ytPathDraft}
                onChange={(e) => setYtPathDraft(e.target.value)}
                onBlur={() => {
                  if (ytPathDraft !== settings.ytDlpPath) {
                    void savePartial({ ytDlpPath: ytPathDraft.trim() }).then(onRefreshTools);
                  }
                }}
                placeholder={t.settings.customPathPlaceholder}
                className="liquid-input w-full h-9.5 px-3.5 rounded-full text-[12px] text-neutral-800 dark:text-[#F5F5F7] font-mono focus:outline-none"
              />
            </div>
          </div>

          {/* FFmpeg card */}
          <div className="p-4 rounded-[24px] bg-black/[0.025] dark:bg-white/[0.03] border border-black/[0.06] dark:border-white/[0.07] space-y-2.5">
            <div className="flex items-center justify-between gap-2">
              <span className="text-[14px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
                {t.settings.ffmpegLabel}
              </span>
              <span
                className={`inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-semibold ${
                  toolStatus?.ffmpegFound
                    ? 'bg-emerald-500/12 text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300'
                    : 'bg-amber-500/12 text-amber-700 dark:bg-amber-500/15 dark:text-amber-300'
                }`}
              >
                {toolStatus?.ffmpegFound ? (
                  <CheckCircle2 className="w-3 h-3" />
                ) : (
                  <AlertCircle className="w-3 h-3" />
                )}
                {toolStatus?.ffmpegFound ? t.settings.toolFound : t.settings.toolMissing}
              </span>
            </div>
            <p className="text-[12px] text-neutral-500 dark:text-[#8E8E93] tabular truncate">
              {t.settings.version}: {toolStatus?.ffmpegVersion || '—'}
            </p>
            <div>
              <label className="block text-[11px] font-medium text-neutral-500 dark:text-[#8E8E93] mb-1.5">
                {t.settings.customPath}
              </label>
              <input
                type="text"
                dir="ltr"
                value={ffPathDraft}
                onChange={(e) => setFfPathDraft(e.target.value)}
                onBlur={() => {
                  if (ffPathDraft !== settings.ffmpegPath) {
                    void savePartial({ ffmpegPath: ffPathDraft.trim() }).then(onRefreshTools);
                  }
                }}
                placeholder={t.settings.customPathPlaceholder}
                className="liquid-input w-full h-9.5 px-3.5 rounded-full text-[12px] text-neutral-800 dark:text-[#F5F5F7] font-mono focus:outline-none"
              />
            </div>
          </div>
        </div>

        {/* Update Feedback */}
        <AnimatePresence>
          {updateResult && (
            <motion.div
              initial={{ opacity: 0, y: -4 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -4 }}
              className={`px-4 py-3 rounded-2xl text-[12.5px] border ${
                updateResult.success
                  ? 'bg-emerald-500/10 border-emerald-500/25 text-emerald-700 dark:text-emerald-300'
                  : 'bg-rose-500/10 border-rose-500/25 text-rose-700 dark:text-rose-300'
              }`}
            >
              {updateResult.message}
            </motion.div>
          )}
        </AnimatePresence>
      </section>
    </div>
  );
};
