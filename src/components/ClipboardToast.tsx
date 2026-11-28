import React from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { Download, Link2, Search, X } from 'lucide-react';
import type { ClipboardUrlEvent } from '@shared/types';
import type { TranslationDictionary } from '@shared/i18n';
import { extractDomain } from '@/lib/format';

interface ClipboardToastProps {
  event: ClipboardUrlEvent | null;
  t: TranslationDictionary;
  onAnalyze: (url: string) => void;
  onQuickDownload: (url: string) => void;
  onDismiss: () => void;
}

export const ClipboardToast: React.FC<ClipboardToastProps> = ({
  event,
  t,
  onAnalyze,
  onQuickDownload,
  onDismiss,
}) => {
  const domain = event ? event.site || extractDomain(event.url) : '';

  return (
    <AnimatePresence>
      {event && (
        <motion.div
          key={event.url}
          initial={{ opacity: 0, y: 24, scale: 0.94 }}
          animate={{ opacity: 1, y: 0, scale: 1 }}
          exit={{ opacity: 0, y: 16, scale: 0.95 }}
          transition={{ type: 'spring', stiffness: 400, damping: 30 }}
          className="fixed bottom-5 end-5 z-50 w-[392px] max-w-[calc(100vw-2rem)] liquid-glass-card rounded-[26px] p-4"
        >
          <div className="flex items-start gap-3">
            <div className="w-10 h-10 liquid-drop-orb flex items-center justify-center shrink-0 mt-0.5">
              <Link2 className="w-4 h-4 text-white" />
            </div>

            <div className="min-w-0 flex-1">
              <div className="flex items-center justify-between gap-2">
                <p className="text-[13.5px] font-semibold text-[var(--ink-primary)]">
                  {t.clipboard.detectedTitle}
                </p>
                <button
                  type="button"
                  onClick={onDismiss}
                  aria-label={t.clipboard.dismiss}
                  className="w-6 h-6 rounded-full flex items-center justify-center text-[var(--ink-secondary)] hover:text-[var(--ink-primary)] hover:bg-black/[0.06] dark:hover:bg-white/[0.1] transition-colors cursor-pointer"
                >
                  <X className="w-3.5 h-3.5" />
                </button>
              </div>

              <span className="inline-block mt-1 px-2.5 py-0.5 rounded-full text-[11px] font-semibold bg-[#007AFF]/[0.12] dark:bg-[#0A84FF]/[0.2] text-[#007AFF] dark:text-[#4DA3FF]">
                {domain}
              </span>

              <p
                dir="ltr"
                className="text-[11.5px] text-[var(--ink-secondary)] truncate mt-1.5 font-mono"
                title={event.url}
              >
                {event.url}
              </p>

              <div className="flex items-center gap-2 mt-3.5">
                <button
                  type="button"
                  onClick={() => onAnalyze(event.url)}
                  className="flex-1 h-9 px-3.5 liquid-btn-primary text-[12px] font-semibold gap-1.5"
                >
                  <Search className="w-3.5 h-3.5" />
                  {t.clipboard.analyze}
                </button>
                <button
                  type="button"
                  onClick={() => onQuickDownload(event.url)}
                  className="flex-1 h-9 px-3.5 liquid-btn-secondary text-[12px] font-semibold gap-1.5"
                >
                  <Download className="w-3.5 h-3.5" />
                  {t.clipboard.download}
                </button>
              </div>
            </div>
          </div>
        </motion.div>
      )}
    </AnimatePresence>
  );
};
