import React, { useMemo, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  Check,
  Clock,
  Copy,
  ExternalLink,
  Film,
  FolderOpen,
  HardDrive,
  History as HistoryIcon,
  Music,
  RotateCcw,
  Search,
  Trash2,
  User,
  X,
} from 'lucide-react';
import type { AppLanguage, HistoryItem } from '@shared/types';
import type { TranslationDictionary } from '@shared/i18n';
import { formatBytes, formatDate, formatDuration } from '@/lib/format';

type HistoryFilter = 'all' | 'video' | 'audio';

interface HistoryPageProps {
  t: TranslationDictionary;
  language: AppLanguage;
  items: HistoryItem[];
  onOpenFile: (filePath: string) => void;
  onOpenFolder: (filePath: string) => void;
  onRedownload: (url: string) => void;
  onDeleteItem: (id: string) => void;
  onClearAll: () => void;
  onNotify: (type: 'success' | 'error' | 'info', message: string) => void;
}

const MORPH_SPRING = {
  type: 'spring' as const,
  stiffness: 380,
  damping: 30,
};

export const HistoryPage: React.FC<HistoryPageProps> = ({
  t,
  language,
  items,
  onOpenFile,
  onOpenFolder,
  onRedownload,
  onDeleteItem,
  onClearAll,
  onNotify,
}) => {
  const [query, setQuery] = useState('');
  const [filter, setFilter] = useState<HistoryFilter>('all');
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [confirmClearOpen, setConfirmClearOpen] = useState(false);

  const filteredItems = useMemo(() => {
    const q = query.trim().toLowerCase();
    return items.filter((item) => {
      if (filter !== 'all' && item.mode !== filter) return false;
      if (!q) return true;
      return (
        item.title.toLowerCase().includes(q) ||
        (item.uploader?.toLowerCase().includes(q) ?? false) ||
        item.url.toLowerCase().includes(q)
      );
    });
  }, [items, query, filter]);

  const handleCopyUrl = async (item: HistoryItem) => {
    try {
      await navigator.clipboard.writeText(item.url);
      setCopiedId(item.id);
      onNotify('info', t.history.copiedUrl);
      setTimeout(() => {
        setCopiedId((prev) => (prev === item.id ? null : prev));
      }, 1800);
    } catch {
      onNotify('error', t.errors.unknownError);
    }
  };

  return (
    <div className="max-w-5xl mx-auto space-y-5 pb-10">
      {/* Header */}
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-[23px] font-bold tracking-tight text-neutral-900 dark:text-[#F5F5F7]">
            {t.history.title}
          </h1>
          <p className="text-[13.5px] text-neutral-500 dark:text-[#8E8E93] mt-1">
            {t.history.subtitle}
          </p>
        </div>

        {items.length > 0 && (
          <button
            type="button"
            onClick={() => setConfirmClearOpen(true)}
            className="liquid-btn-secondary h-9.5 px-4 rounded-full text-[12.5px] font-semibold text-rose-600 dark:text-rose-400 hover:border-rose-500/40 inline-flex items-center gap-1.5 cursor-pointer"
          >
            <Trash2 className="w-3.5 h-3.5" />
            {t.history.clearAll}
          </button>
        )}
      </div>

      {/* SaaS Glass Search & Morphing Type Filter Bar */}
      {items.length > 0 && (
        <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-3">
          <div className="liquid-input flex-1 h-11 rounded-full flex items-center gap-2.5 px-4 pe-2">
            <Search className="w-4 h-4 text-neutral-400 dark:text-[#8E8E93] shrink-0 pointer-events-none" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder={t.history.searchPlaceholder}
              className="flex-1 min-w-0 h-full bg-transparent border-0 text-[13px] text-neutral-900 dark:text-[#F5F5F7] placeholder:text-neutral-400 dark:placeholder:text-[#6E6E73] focus:outline-none"
            />
            {query && (
              <button
                type="button"
                onClick={() => setQuery('')}
                className="h-7 w-7 rounded-full flex items-center justify-center text-neutral-400 hover:text-neutral-800 dark:hover:text-[#F5F5F7] hover:bg-black/[0.06] dark:hover:bg-white/[0.08] transition-colors cursor-pointer"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            )}
          </div>

          <div className="liquid-pill rounded-full p-1 inline-flex items-center gap-1 shrink-0 self-start sm:self-auto">
            {(
              [
                { id: 'all', label: t.history.filterAll },
                { id: 'video', label: t.history.filterVideo },
                { id: 'audio', label: t.history.filterAudio },
              ] as const
            ).map((opt) => {
              const active = filter === opt.id;
              return (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => setFilter(opt.id)}
                  className={`relative h-8.5 px-4 rounded-full text-[12.5px] font-semibold transition-colors cursor-pointer ${
                    active
                      ? 'text-white'
                      : 'text-neutral-600 dark:text-[#A1A1AA] hover:text-neutral-900 dark:hover:text-[#F5F5F7]'
                  }`}
                >
                  {active && (
                    <motion.span
                      layoutId="history-filter-morph"
                      transition={MORPH_SPRING}
                      className="absolute inset-0 rounded-full bg-gradient-to-b from-[#1A8CFF] to-[#007AFF] shadow-[0_2px_10px_rgba(0,122,255,0.36),inset_0_1px_0_rgba(255,255,255,0.32)]"
                    />
                  )}
                  <span className="relative z-10">{opt.label}</span>
                </button>
              );
            })}
          </div>
        </div>
      )}

      {/* List or Empty State */}
      {items.length === 0 ? (
        <motion.div
          initial={{ opacity: 0, y: 10 }}
          animate={{ opacity: 1, y: 0 }}
          transition={MORPH_SPRING}
          className="liquid-glass-card rounded-[32px] p-12 text-center"
        >
          <div className="liquid-drop-orb w-14 h-14 rounded-full flex items-center justify-center mx-auto mb-4">
            <HistoryIcon className="w-6 h-6 text-white" />
          </div>
          <h2 className="text-[16px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
            {t.history.emptyTitle}
          </h2>
          <p className="text-[13px] text-neutral-500 dark:text-[#8E8E93] mt-1">
            {t.history.emptyDescription}
          </p>
        </motion.div>
      ) : filteredItems.length === 0 ? (
        <motion.div
          initial={{ opacity: 0, y: 8 }}
          animate={{ opacity: 1, y: 0 }}
          transition={MORPH_SPRING}
          className="liquid-glass-card rounded-[28px] p-10 text-center"
        >
          <p className="text-[14px] font-semibold text-neutral-700 dark:text-[#D1D1D6]">
            {t.history.noSearchResults}
          </p>
        </motion.div>
      ) : (
        <div className="liquid-glass-card rounded-[28px] overflow-hidden divide-y divide-black/[0.06] dark:divide-white/[0.07]">
          <AnimatePresence initial={false}>
            {filteredItems.map((item) => (
              <motion.article
                key={item.id}
                layout
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0, height: 0 }}
                transition={MORPH_SPRING}
                className="p-4 sm:p-5 flex flex-col sm:flex-row gap-4 hover:bg-black/[0.02] dark:hover:bg-white/[0.03] transition-colors"
              >
                {/* Thumbnail */}
                <div className="w-full sm:w-38 aspect-video sm:aspect-[16/10] rounded-2xl overflow-hidden bg-black/[0.06] dark:bg-black/40 border border-black/[0.07] dark:border-white/[0.08] shrink-0 flex items-center justify-center relative">
                  {item.thumbnail ? (
                    <img
                      src={item.thumbnail}
                      alt={item.title}
                      className="w-full h-full object-cover"
                    />
                  ) : item.mode === 'audio' ? (
                    <Music className="w-6 h-6 text-neutral-400 dark:text-[#6E6E73]" />
                  ) : (
                    <Film className="w-6 h-6 text-neutral-400 dark:text-[#6E6E73]" />
                  )}
                  {item.duration !== undefined && item.duration > 0 && (
                    <span className="tabular absolute bottom-2 end-2 px-2 py-0.5 rounded-full bg-black/75 backdrop-blur-md text-white text-[10px] font-semibold">
                      {formatDuration(item.duration)}
                    </span>
                  )}
                </div>

                {/* Meta & Actions */}
                <div className="flex-1 min-w-0 flex flex-col justify-between gap-3">
                  <div>
                    <h3 className="text-[14.5px] font-bold text-neutral-900 dark:text-[#F5F5F7] truncate">
                      {item.title}
                    </h3>
                    <div className="flex flex-wrap items-center gap-2 mt-2 text-[11.5px] text-neutral-500 dark:text-[#8E8E93]">
                      <span className="px-2.5 py-0.5 rounded-full bg-[#007AFF]/12 dark:bg-[#0A84FF]/15 text-[#007AFF] dark:text-[#38A3FF] font-bold uppercase text-[10.5px]">
                        {item.format}
                      </span>
                      <span className="px-2.5 py-0.5 rounded-full bg-black/[0.045] dark:bg-white/[0.06] text-neutral-600 dark:text-[#D1D1D6] font-semibold text-[10.5px]">
                        {item.mode === 'audio'
                          ? t.preview.audioMode
                          : item.quality === 'best'
                            ? 'MAX'
                            : `${item.quality}p`}
                      </span>
                      {item.uploader && (
                        <span className="inline-flex items-center gap-1">
                          <User className="w-3.5 h-3.5" />
                          {item.uploader}
                        </span>
                      )}
                      {item.fileSize ? (
                        <span className="inline-flex items-center gap-1 tabular">
                          <HardDrive className="w-3.5 h-3.5" />
                          {formatBytes(item.fileSize)}
                        </span>
                      ) : null}
                      <span className="inline-flex items-center gap-1 tabular">
                        <Clock className="w-3.5 h-3.5" />
                        {formatDate(item.completedAt, language)}
                      </span>
                    </div>
                  </div>

                  {/* Pill & Circular Actions Row */}
                  <div className="flex flex-wrap items-center gap-2">
                    <button
                      type="button"
                      onClick={() => onOpenFile(item.filePath)}
                      className="liquid-btn-primary h-8.5 px-3.5 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 cursor-pointer"
                    >
                      <ExternalLink className="w-3.5 h-3.5" />
                      {t.history.openFile}
                    </button>
                    <button
                      type="button"
                      onClick={() => onOpenFolder(item.filePath)}
                      className="liquid-btn-secondary h-8.5 px-3.5 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 cursor-pointer"
                    >
                      <FolderOpen className="w-3.5 h-3.5 text-[#007AFF] dark:text-[#0A84FF]" />
                      {t.history.openFolder}
                    </button>
                    <button
                      type="button"
                      onClick={() => onRedownload(item.url)}
                      className="liquid-btn-secondary h-8.5 px-3.5 rounded-full text-[12px] font-semibold inline-flex items-center gap-1.5 cursor-pointer"
                    >
                      <RotateCcw className="w-3.5 h-3.5" />
                      {t.history.redownload}
                    </button>
                    <button
                      type="button"
                      onClick={() => void handleCopyUrl(item)}
                      title={t.history.copyUrl}
                      className="liquid-btn-secondary h-8.5 w-8.5 rounded-full inline-flex items-center justify-center cursor-pointer"
                    >
                      {copiedId === item.id ? (
                        <Check className="w-3.5 h-3.5 text-emerald-500" />
                      ) : (
                        <Copy className="w-3.5 h-3.5" />
                      )}
                    </button>
                    <button
                      type="button"
                      onClick={() => onDeleteItem(item.id)}
                      title={t.history.deleteItem}
                      className="h-8.5 w-8.5 rounded-full text-neutral-400 hover:text-rose-500 hover:bg-rose-500/12 inline-flex items-center justify-center transition-colors ms-auto cursor-pointer"
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                </div>
              </motion.article>
            ))}
          </AnimatePresence>
        </div>
      )}

      {/* Confirm Clear History Modal */}
      <AnimatePresence>
        {confirmClearOpen && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/55 backdrop-blur-md"
          >
            <motion.div
              initial={{ opacity: 0, scale: 0.94, y: 10 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              exit={{ opacity: 0, scale: 0.94, y: 10 }}
              transition={MORPH_SPRING}
              className="w-full max-w-md liquid-glass-card rounded-[32px] overflow-hidden"
            >
              <div className="p-6 space-y-2">
                <h3 className="text-[16px] font-bold text-neutral-900 dark:text-[#F5F5F7]">
                  {t.history.confirmClearTitle}
                </h3>
                <p className="text-[13px] text-neutral-500 dark:text-[#8E8E93] leading-relaxed">
                  {t.history.confirmClearMessage}
                </p>
              </div>
              <div className="px-6 py-4 bg-black/[0.02] dark:bg-white/[0.02] border-t border-black/[0.07] dark:border-white/[0.08] flex items-center justify-end gap-2.5">
                <button
                  type="button"
                  onClick={() => setConfirmClearOpen(false)}
                  className="liquid-btn-secondary h-9.5 px-4.5 rounded-full text-[13px] font-semibold cursor-pointer"
                >
                  {t.history.cancel}
                </button>
                <button
                  type="button"
                  onClick={() => {
                    onClearAll();
                    setConfirmClearOpen(false);
                  }}
                  className="h-9.5 px-5 rounded-full bg-rose-600 hover:bg-rose-700 text-white text-[13px] font-semibold shadow-[0_2px_12px_rgba(225,29,72,0.35)] transition-colors cursor-pointer"
                >
                  {t.history.confirm}
                </button>
              </div>
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
};
