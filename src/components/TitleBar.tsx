import React from 'react';
import { motion } from 'framer-motion';
import { Languages, Minus, Moon, Square, Sun, X } from 'lucide-react';
import type { AppLanguage, WindowAction } from '@shared/types';
import type { TranslationDictionary } from '@shared/i18n';
import { BrandLogo } from '@/components/BrandLogo';

interface TitleBarProps {
  t: TranslationDictionary;
  language: AppLanguage;
  resolvedTheme: 'light' | 'dark';
  onToggleTheme: () => void;
  onToggleLanguage: () => void;
  onWindowControl: (action: WindowAction) => void;
}

export const TitleBar: React.FC<TitleBarProps> = ({
  t,
  language,
  resolvedTheme,
  onToggleTheme,
  onToggleLanguage,
  onWindowControl,
}) => {
  return (
    <header
      dir="ltr"
      className="drag-region h-[54px] shrink-0 flex items-center justify-between px-4 select-none z-30"
    >
      {/* Left: Brand mark & wordmark */}
      <div className="flex items-center gap-3 min-w-0">
        <BrandLogo
          size={30}
          showWordmark
          subtitle={t.app.tagline}
          className="min-w-0"
        />
      </div>

      {/* Right: Quick actions + Windows-style Rounded Pill Window Controls (always top-right) */}
      <div className="no-drag flex items-center gap-2">
        {/* Language & Theme Pill */}
        <div className="liquid-pill h-9 px-1 flex items-center gap-0.5">
          <button
            type="button"
            onClick={onToggleLanguage}
            title={language === 'ar' ? 'Switch to English' : 'التبديل إلى العربية'}
            className="h-7 px-2.5 rounded-full flex items-center gap-1.5 text-[11.5px] font-semibold text-[var(--ink-secondary)] hover:text-[var(--ink-primary)] hover:bg-black/[0.05] dark:hover:bg-white/[0.08] transition-colors cursor-pointer"
          >
            <Languages className="w-3.5 h-3.5 text-[#007AFF] dark:text-[#0A84FF]" />
            <span className="tabular tracking-wide">{language === 'ar' ? 'EN' : 'AR'}</span>
          </button>

          <div className="w-px h-3.5 bg-black/[0.08] dark:bg-white/[0.1]" />

          <button
            type="button"
            onClick={onToggleTheme}
            title={resolvedTheme === 'dark' ? t.settings.themeLight : t.settings.themeDark}
            aria-label={resolvedTheme === 'dark' ? t.settings.themeLight : t.settings.themeDark}
            className="h-7 w-7 rounded-full flex items-center justify-center text-[var(--ink-primary)] hover:bg-black/[0.06] dark:hover:bg-white/[0.09] transition-colors cursor-pointer overflow-hidden"
          >
            <motion.span
              key={resolvedTheme}
              initial={{ rotate: -35, scale: 0.72, opacity: 0.6 }}
              animate={{ rotate: 0, scale: 1, opacity: 1 }}
              transition={{ duration: 0.2, ease: [0.22, 1, 0.36, 1] }}
              className="flex items-center justify-center"
            >
              {resolvedTheme === 'dark' ? (
                <Sun className="w-3.5 h-3.5 text-amber-400" strokeWidth={2.1} />
              ) : (
                <Moon className="w-3.5 h-3.5 text-zinc-700" strokeWidth={2.1} />
              )}
            </motion.span>
          </button>
        </div>

        {/* Rounded Pill Window Controls (Minimize, Maximize, Close on far right) */}
        <div className="liquid-pill h-9 px-1 flex items-center gap-0.5">
          <button
            type="button"
            onClick={() => onWindowControl('minimize')}
            title={t.window.minimize}
            aria-label={t.window.minimize}
            className="h-7 w-7 rounded-full flex items-center justify-center text-[var(--ink-secondary)] hover:text-[var(--ink-primary)] hover:bg-black/[0.06] dark:hover:bg-white/[0.09] transition-colors cursor-pointer"
          >
            <Minus className="w-3.5 h-3.5" />
          </button>
          <button
            type="button"
            onClick={() => onWindowControl('toggle-maximize')}
            title={t.window.maximize}
            aria-label={t.window.maximize}
            className="h-7 w-7 rounded-full flex items-center justify-center text-[var(--ink-secondary)] hover:text-[var(--ink-primary)] hover:bg-black/[0.06] dark:hover:bg-white/[0.09] transition-colors cursor-pointer"
          >
            <Square className="w-3 h-3" />
          </button>
          <button
            type="button"
            onClick={() => onWindowControl('close')}
            title={t.window.close}
            aria-label={t.window.close}
            className="h-7 w-7 rounded-full flex items-center justify-center text-[var(--ink-secondary)] hover:bg-rose-500 hover:text-white transition-colors cursor-pointer"
          >
            <X className="w-3.5 h-3.5" />
          </button>
        </div>
      </div>
    </header>
  );
};
