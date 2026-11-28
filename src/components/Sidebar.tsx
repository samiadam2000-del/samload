import React from 'react';
import { motion } from 'framer-motion';
import {
  Download,
  History,
  Layers,
  Settings,
  CheckCircle2,
  AlertCircle,
  Cpu,
} from 'lucide-react';
import type { ToolStatus } from '@shared/types';
import type { TranslationDictionary } from '@shared/i18n';

export type NavTab = 'home' | 'queue' | 'history' | 'settings';

interface SidebarProps {
  t: TranslationDictionary;
  activeTab: NavTab;
  onSelectTab: (tab: NavTab) => void;
  activeQueueCount: number;
  historyCount: number;
  toolStatus: ToolStatus | null;
}

export const Sidebar: React.FC<SidebarProps> = ({
  t,
  activeTab,
  onSelectTab,
  activeQueueCount,
  historyCount,
  toolStatus,
}) => {
  const navItems: Array<{
    id: NavTab;
    label: string;
    icon: React.ComponentType<{ className?: string }>;
    badge?: number;
    badgeActive?: boolean;
  }> = [
    {
      id: 'home',
      label: t.nav.home,
      icon: Download,
    },
    {
      id: 'queue',
      label: t.nav.queue,
      icon: Layers,
      badge: activeQueueCount,
      badgeActive: activeQueueCount > 0,
    },
    {
      id: 'history',
      label: t.nav.history,
      icon: History,
      badge: historyCount > 0 ? historyCount : undefined,
      badgeActive: false,
    },
    {
      id: 'settings',
      label: t.nav.settings,
      icon: Settings,
    },
  ];

  const ytReady = toolStatus?.ytDlpFound ?? false;
  const ffReady = toolStatus?.ffmpegFound ?? false;

  return (
    <aside className="m-3 mt-1 w-[228px] shrink-0 rounded-[28px] liquid-glass p-3 flex flex-col justify-between select-none z-20">
      {/* Primary Navigation */}
      <nav className="space-y-1.5">
        {navItems.map((item) => {
          const Icon = item.icon;
          const isActive = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectTab(item.id)}
              className={`group relative w-full flex items-center justify-between gap-2.5 px-3.5 py-2.5 rounded-full text-[13.5px] transition-colors duration-150 cursor-pointer ${
                isActive
                  ? 'text-[#007AFF] dark:text-white font-semibold'
                  : 'text-[var(--ink-secondary)] hover:text-[var(--ink-primary)] hover:bg-black/[0.035] dark:hover:bg-white/[0.05] font-medium'
              }`}
            >
              {isActive && (
                <motion.div
                  layoutId="sidebar-active-morph"
                  transition={{ type: 'spring', stiffness: 380, damping: 30 }}
                  className="absolute inset-0 rounded-full bg-[#007AFF]/[0.12] dark:bg-[#007AFF]/[0.24] border border-[#007AFF]/20 dark:border-[#0A84FF]/35 shadow-[inset_0_1px_1px_rgba(255,255,255,0.85),0_4px_14px_-4px_rgba(0,122,255,0.22)] dark:shadow-[inset_0_1px_0_rgba(255,255,255,0.2),0_6px_18px_-4px_rgba(0,122,255,0.36)]"
                />
              )}

              <span className="relative z-10 flex items-center gap-2.5 min-w-0">
                <Icon
                  className={`w-[18px] h-[18px] shrink-0 transition-colors ${
                    isActive
                      ? 'text-[#007AFF] dark:text-[#4DA3FF]'
                      : 'text-[var(--ink-secondary)] group-hover:text-[var(--ink-primary)]'
                  }`}
                />
                <span className="truncate">{item.label}</span>
              </span>

              {item.badge !== undefined && item.badge > 0 && (
                <span
                  className={`relative z-10 tabular text-[11px] font-semibold px-2 py-0.5 rounded-full leading-none ${
                    item.badgeActive
                      ? 'bg-[#007AFF] text-white shadow-[0_2px_8px_-1px_rgba(0,122,255,0.5)]'
                      : 'bg-black/[0.06] text-[var(--ink-secondary)] dark:bg-white/[0.1] dark:text-[#D1D1D6]'
                  }`}
                >
                  {item.badge}
                </span>
              )}
            </button>
          );
        })}
      </nav>

      {/* Bottom Engine Status Pills */}
      <div className="pt-3 border-t border-black/[0.06] dark:border-white/[0.08] space-y-1.5">
        <div className="flex items-center gap-1.5 px-2.5 mb-1">
          <Cpu className="w-3.5 h-3.5 text-[var(--ink-secondary)]" />
          <span className="text-[10.5px] font-semibold uppercase tracking-wider text-[var(--ink-secondary)]">
            {t.settings.toolsSection}
          </span>
        </div>

        <button
          type="button"
          onClick={() => onSelectTab('settings')}
          className="w-full liquid-pill px-3 py-2 flex items-center justify-between text-[12px] hover:border-[#007AFF]/35 transition-colors cursor-pointer"
        >
          <span className="font-medium text-[var(--ink-primary)]">yt-dlp</span>
          <span
            className={`inline-flex items-center gap-1 text-[11px] font-medium ${
              ytReady
                ? 'text-emerald-600 dark:text-emerald-400'
                : 'text-amber-600 dark:text-amber-400'
            }`}
          >
            {ytReady ? (
              <CheckCircle2 className="w-3.5 h-3.5" />
            ) : (
              <AlertCircle className="w-3.5 h-3.5" />
            )}
            {ytReady ? t.settings.toolFound : t.settings.toolMissing}
          </span>
        </button>

        <button
          type="button"
          onClick={() => onSelectTab('settings')}
          className="w-full liquid-pill px-3 py-2 flex items-center justify-between text-[12px] hover:border-[#007AFF]/35 transition-colors cursor-pointer"
        >
          <span className="font-medium text-[var(--ink-primary)]">FFmpeg</span>
          <span
            className={`inline-flex items-center gap-1 text-[11px] font-medium ${
              ffReady
                ? 'text-emerald-600 dark:text-emerald-400'
                : 'text-amber-600 dark:text-amber-400'
            }`}
          >
            {ffReady ? (
              <CheckCircle2 className="w-3.5 h-3.5" />
            ) : (
              <AlertCircle className="w-3.5 h-3.5" />
            )}
            {ffReady ? t.settings.toolFound : t.settings.toolMissing}
          </span>
        </button>
      </div>
    </aside>
  );
};
