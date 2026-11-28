import React, { useMemo, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  AlertCircle,
  CheckCircle2,
  Clock,
  ExternalLink,
  Film,
  FolderOpen,
  Gauge,
  HardDrive,
  Layers,
  Loader2,
  Music,
  Pause,
  Play,
  Plus,
  RotateCcw,
  Trash2,
  XCircle,
} from 'lucide-react';
import type { DownloadStatus, DownloadTask } from '@shared/types';
import type { TranslationDictionary } from '@shared/i18n';
import { extractDomain, formatBytes, formatSpeed } from '@/lib/format';

type QueueFilter = 'all' | 'active' | 'completed' | 'failed';

interface QueuePageProps {
  t: TranslationDictionary;
  tasks: DownloadTask[];
  onPause: (id: string) => void;
  onResume: (id: string) => void;
  onCancel: (id: string) => void;
  onRetry: (id: string) => void;
  onClearCompleted: () => void;
  onOpenFile: (path: string) => void;
  onOpenFolder: (path: string) => void;
  onGoToHome: () => void;
}

const ACTIVE_STATUSES: DownloadStatus[] = ['queued', 'fetching', 'downloading', 'merging', 'paused'];
const FAILED_STATUSES: DownloadStatus[] = ['failed', 'cancelled'];

const MORPH_SPRING = {
  type: 'spring' as const,
  stiffness: 380,
  damping: 30,
};

function getStatusBadgeStyle(status: DownloadStatus): string {
  switch (status) {
    case 'downloading':
    case 'fetching':
    case 'merging':
      return 'bg-[#007AFF]/12 text-[#007AFF] border-[#007AFF]/25 dark:bg-[#0A84FF]/15 dark:text-[#38A3FF] dark:border-[#0A84FF]/30';
    case 'queued':
      return 'bg-black/[0.045] text-neutral-600 border-black/[0.08] dark:bg-white/[0.07] dark:text-[#A1A1AA] dark:border-white/[0.09]';
    case 'paused':
      return 'bg-amber-500/12 text-amber-700 border-amber-500/25 dark:bg-amber-500/15 dark:text-amber-300 dark:border-amber-500/30';
    case 'completed':
      return 'bg-emerald-500/12 text-emerald-700 border-emerald-500/25 dark:bg-emerald-500/15 dark:text-emerald-300 dark:border-emerald-500/30';
    case 'failed':
    case 'cancelled':
      return 'bg-rose-500/12 text-rose-700 border-rose-500/25 dark:bg-rose-500/15 dark:text-rose-300 dark:border-rose-500/30';
  }
}

export const QueuePage: React.FC<QueuePageProps> = ({
  t,
  tasks,
  onPause,
  onResume,
  onCancel,
  onRetry,
  onClearCompleted,
  onOpenFile,
  onOpenFolder,
  onGoToHome,
}) => {
  const [filter, setFilter] = useState<QueueFilter>('all');

  const counts = useMemo(() => {
    const active = tasks.filter((item) => ACTIVE_STATUSES.includes(item.status)).length;
    const completed = tasks.filter((item) => item.status === 'completed').length;
    const failed = tasks.filter((item) => FAILED_STATUSES.includes(item.status)).length;
    return { all: tasks.length, active, completed, failed };
  }, [tasks]);

  const filteredTasks = useMemo(() => {
    switch (filter) {
      case 'active':
        return tasks.filter((item) => ACTIVE_STATUSES.includes(item.status));
      case 'completed':
        return tasks.filter((item) => item.status === 'completed');
      case 'failed':
        return tasks.filter((item) => FAILED_STATUSES.includes(item.status));
      default:
        return tasks;
    }
  }, [tasks, filter]);

  const hasClearable = counts.completed > 0 || counts.failed > 0;

  return (
    <div className="max-w-5xl mx-auto space-y-5 pb-10">
      {/* Header */}
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-[23px] font-bold tracking-tight text-neutral-900 dark:text-[#F5F5F7]">
            {t.queue.title}
          </h1>
          <p className="text-[13.5px] text-neutral-500 dark:text-[#8E8E93] mt-1">
            {t.queue.subtitle}
          </p>
        </div>

        <div className="flex items-center gap-2">
          {hasClearable && (
            <button
              type="button"
              onClick={onClearCompleted}
              className="liquid-btn-secondary h-9.5 px-4 rounded-full text-[12.5px] font-semibold inline-flex items-center gap-1.5 hover:border-rose-500/40 cursor-pointer"
            >
              <Trash2 className="w-3.5 h-3.5 text-rose-500" />
              {t.queue.clearCompleted}
            </button>
          )}
          <button
            type="button"
            onClick={onGoToHome}
            className="liquid-btn-primary h-9.5 px-4.5 rounded-full text-[12.5px] font-semibold inline-flex items-center gap-1.5 cursor-pointer"
          >
            <Plus className="w-4 h-4" />
            {t.queue.goToHome}
          </button>
        </div>
      </div>

      {/* Morphing Filter Pills */}
      {tasks.length > 0 && (
        <div className="liquid-pill rounded-full p-1 inline-flex flex-wrap items-center gap-1">
          {(
            [
              { id: 'all', label: t.history.filterAll, count: counts.all },
              { id: 'active', label: t.queue.activeCount, count: counts.active },
              { id: 'completed', label: t.queue.completedCount, count: counts.completed },
              { id: 'failed', label: t.status.failed, count: counts.failed },
            ] as const
          ).map((tab) => {
            const active = filter === tab.id;
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setFilter(tab.id)}
                className={`relative h-8.5 px-3.5 rounded-full text-[12.5px] font-semibold inline-flex items-center gap-1.5 transition-colors cursor-pointer ${
                  active
                    ? 'text-white'
                    : 'text-neutral-600 dark:text-[#A1A1AA] hover:text-neutral-900 dark:hover:text-[#F5F5F7]'
                }`}
              >
                {active && (
                  <motion.span
                    layoutId="queue-filter-morph"
                    transition={MORPH_SPRING}
                    className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_10px_rgba(0,122,255,0.36),inset_0_1px_0_rgba(255,255,255,0.32)]"
                  />
                )}
                <span className="relative z-10">{tab.label}</span>
                <span
                  className={`relative z-10 tabular text-[10.5px] px-1.5 py-0.5 rounded-full leading-none ${
                    active
                      ? 'bg-white/22 text-white'
                      : 'bg-black/[0.06] dark:bg-white/[0.08] text-neutral-600 dark:text-[#D1D1D6]'
                  }`}
                >
                  {tab.count}
                </span>
              </button>
            );
          })}
        </div>
      )}

      {/* Empty State or Task List */}
      {filteredTasks.length === 0 ? (
        <motion.div
          initial={{ opacity: 0, y: 10 }}
          animate={{ opacity: 1, y: 0 }}
          transition={MORPH_SPRING}
          className="liquid-glass-card rounded-[32px] p-12 text-center"
        >
          <div className="liquid-drop-orb w-14 h-14 rounded-full flex items-center justify-center mx-auto mb-4">
            <Layers className="w-6 h-6 text-white" />
          </div>
          <h2 className="text-[16px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
            {t.queue.emptyTitle}
          </h2>
          <p className="text-[13px] text-neutral-500 dark:text-[#8E8E93] mt-1">
            {t.queue.emptyDescription}
          </p>
          <button
            type="button"
            onClick={onGoToHome}
            className="liquid-btn-primary mt-5 h-10 px-5 rounded-full text-[13px] font-semibold inline-flex items-center gap-1.5 cursor-pointer"
          >
            <Plus className="w-4 h-4" />
            {t.queue.goToHome}
          </button>
        </motion.div>
      ) : (
        <div className="space-y-3.5">
          <AnimatePresence initial={false}>
            {filteredTasks.map((task) => {
              const pct = Math.max(0, Math.min(100, Math.round(task.progress || 0)));
              const isRunning =
                task.status === 'downloading' ||
                task.status === 'fetching' ||
                task.status === 'merging';
              const isPaused = task.status === 'paused';
              const isQueued = task.status === 'queued';
              const isCompleted = task.status === 'completed';
              const isFailedOrCancelled = task.status === 'failed' || task.status === 'cancelled';

              const displayTitle = task.request.title || extractDomain(task.request.url);
              const qualityLabel =
                task.request.mode === 'audio'
                  ? t.preview.audioMode
                  : task.request.quality === 'best'
                    ? 'MAX'
                    : `${task.request.quality}p`;

              return (
                <motion.article
                  key={task.id}
                  layout
                  initial={{ opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  exit={{ opacity: 0, scale: 0.97 }}
                  transition={MORPH_SPRING}
                  className="liquid-glass-card rounded-[28px] p-4 sm:p-5 flex flex-col sm:flex-row gap-4"
                >
                  {/* Thumbnail */}
                  <div className="w-full sm:w-40 aspect-video sm:aspect-[16/10] rounded-2xl overflow-hidden bg-black/[0.06] dark:bg-black/40 border border-black/[0.07] dark:border-white/[0.08] shrink-0 flex items-center justify-center relative">
                    {task.request.thumbnail ? (
                      <img
                        src={task.request.thumbnail}
                        alt={displayTitle}
                        className="w-full h-full object-cover"
                      />
                    ) : task.request.mode === 'audio' ? (
                      <Music className="w-6 h-6 text-neutral-400 dark:text-[#6E6E73]" />
                    ) : (
                      <Film className="w-6 h-6 text-neutral-400 dark:text-[#6E6E73]" />
                    )}
                    <span className="absolute bottom-2 end-2 px-2 py-0.5 rounded-full bg-black/75 backdrop-blur-md text-white text-[10px] font-bold uppercase tracking-wide">
                      {task.request.format}
                    </span>
                  </div>

                  {/* Details + Progress */}
                  <div className="flex-1 min-w-0 flex flex-col justify-between gap-3">
                    <div className="flex flex-wrap items-start justify-between gap-2">
                      <div className="min-w-0 flex-1">
                        <h3 className="text-[14.5px] font-bold text-neutral-900 dark:text-[#F5F5F7] truncate">
                          {displayTitle}
                        </h3>
                        <div className="flex flex-wrap items-center gap-1.5 mt-1.5">
                          <span className="px-2.5 py-0.5 rounded-full bg-[#007AFF]/12 dark:bg-[#0A84FF]/15 text-[#007AFF] dark:text-[#38A3FF] text-[11px] font-semibold">
                            {qualityLabel}
                          </span>
                          <span className="px-2.5 py-0.5 rounded-full bg-black/[0.045] dark:bg-white/[0.06] text-[11px] font-semibold uppercase text-neutral-600 dark:text-[#D1D1D6]">
                            {task.request.format}
                          </span>
                          {task.request.uploader && (
                            <span className="text-[11.5px] text-neutral-500 dark:text-[#8E8E93] truncate max-w-[200px]">
                              {task.request.uploader}
                            </span>
                          )}
                        </div>
                      </div>

                      {/* Rounded Status Badge */}
                      <span
                        className={`inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11.5px] font-semibold border shrink-0 ${getStatusBadgeStyle(
                          task.status,
                        )}`}
                      >
                        {isRunning && <Loader2 className="w-3 h-3 animate-spin" />}
                        {isCompleted && <CheckCircle2 className="w-3 h-3" />}
                        {isFailedOrCancelled && <AlertCircle className="w-3 h-3" />}
                        {t.status[task.status]}
                      </span>
                    </div>

                    {/* Glossy Azure Rounded Progress Bar */}
                    <div className="space-y-2">
                      <div className="h-2.5 w-full rounded-full bg-black/[0.06] dark:bg-white/[0.08] overflow-hidden p-[1px]">
                        <div
                          className={`h-full rounded-full transition-all duration-300 ${
                            isCompleted
                              ? 'bg-gradient-to-r from-emerald-500 to-emerald-400 shadow-[0_0_10px_rgba(16,185,129,0.4)]'
                              : isFailedOrCancelled
                                ? 'bg-gradient-to-r from-rose-500 to-rose-400'
                                : isPaused
                                  ? 'bg-gradient-to-r from-amber-500 to-amber-400'
                                  : 'bg-gradient-to-r from-[#0066D6] via-[#007AFF] to-[#38A3FF] shadow-[0_0_12px_rgba(0,122,255,0.45)]'
                          }`}
                          style={{ width: `${isCompleted ? 100 : pct}%` }}
                        />
                      </div>

                      {/* Live Metrics + Pill Action Buttons */}
                      <div className="flex flex-wrap items-center justify-between gap-2 text-[11.5px] text-neutral-500 dark:text-[#8E8E93] tabular">
                        <div className="flex flex-wrap items-center gap-x-4 gap-y-1">
                          <span className="font-bold text-neutral-900 dark:text-[#F5F5F7]">
                            {isCompleted ? '100%' : `${pct}%`}
                          </span>
                          {task.speed && isRunning && (
                            <span className="inline-flex items-center gap-1">
                              <Gauge className="w-3.5 h-3.5 text-[#007AFF] dark:text-[#0A84FF]" />
                              {formatSpeed(task.speed)}
                            </span>
                          )}
                          {(task.downloadedBytes || task.totalBytes) && (
                            <span className="inline-flex items-center gap-1">
                              <HardDrive className="w-3.5 h-3.5 text-neutral-400" />
                              {formatBytes(task.downloadedBytes)} / {formatBytes(task.totalBytes)}
                            </span>
                          )}
                          {task.eta && isRunning && (
                            <span className="inline-flex items-center gap-1">
                              <Clock className="w-3.5 h-3.5 text-neutral-400" />
                              {task.eta}
                            </span>
                          )}
                        </div>

                        <div className="flex flex-wrap items-center gap-1.5">
                          {(isRunning || isQueued) && (
                            <button
                              type="button"
                              onClick={() => onPause(task.id)}
                              title={t.queue.pause}
                              className="liquid-btn-secondary h-8 px-3 rounded-full text-[11.5px] font-semibold inline-flex items-center gap-1 cursor-pointer"
                            >
                              <Pause className="w-3 h-3" />
                              {t.queue.pause}
                            </button>
                          )}
                          {isPaused && (
                            <button
                              type="button"
                              onClick={() => onResume(task.id)}
                              title={t.queue.resume}
                              className="liquid-btn-primary h-8 px-3.5 rounded-full text-[11.5px] font-semibold inline-flex items-center gap-1 cursor-pointer"
                            >
                              <Play className="w-3 h-3" />
                              {t.queue.resume}
                            </button>
                          )}
                          {(isRunning || isQueued || isPaused) && (
                            <button
                              type="button"
                              onClick={() => onCancel(task.id)}
                              title={t.queue.cancel}
                              className="h-8 px-3 rounded-full bg-rose-500/10 hover:bg-rose-500/18 border border-rose-500/20 text-rose-600 dark:text-rose-400 text-[11.5px] font-semibold inline-flex items-center gap-1 transition-colors cursor-pointer"
                            >
                              <XCircle className="w-3 h-3" />
                              {t.queue.cancel}
                            </button>
                          )}
                          {isFailedOrCancelled && (
                            <button
                              type="button"
                              onClick={() => onRetry(task.id)}
                              className="h-8 px-3.5 rounded-full bg-[#007AFF]/12 hover:bg-[#007AFF]/20 border border-[#007AFF]/25 text-[#007AFF] dark:text-[#38A3FF] text-[11.5px] font-semibold inline-flex items-center gap-1 transition-colors cursor-pointer"
                            >
                              <RotateCcw className="w-3 h-3" />
                              {t.queue.retry}
                            </button>
                          )}
                          {isCompleted && task.filePath && (
                            <>
                              <button
                                type="button"
                                onClick={() => onOpenFile(task.filePath!)}
                                className="liquid-btn-primary h-8 px-3.5 rounded-full text-[11.5px] font-semibold inline-flex items-center gap-1 cursor-pointer"
                              >
                                <ExternalLink className="w-3 h-3" />
                                {t.queue.openFile}
                              </button>
                              <button
                                type="button"
                                onClick={() => onOpenFolder(task.filePath!)}
                                className="liquid-btn-secondary h-8 px-3 rounded-full text-[11.5px] font-semibold inline-flex items-center gap-1 cursor-pointer"
                              >
                                <FolderOpen className="w-3 h-3 text-[#007AFF] dark:text-[#0A84FF]" />
                                {t.queue.openFolder}
                              </button>
                            </>
                          )}
                        </div>
                      </div>

                      {task.error && (
                        <p className="text-[11.5px] text-rose-600 dark:text-rose-300 bg-rose-500/10 border border-rose-500/20 px-3.5 py-2 rounded-2xl">
                          {task.error}
                        </p>
                      )}
                    </div>
                  </div>
                </motion.article>
              );
            })}
          </AnimatePresence>
        </div>
      )}
    </div>
  );
};
