import { app } from 'electron';
import fs from 'node:fs';
import path from 'node:path';
import type { AppSettings, HistoryItem } from '../src/shared/types';

const SETTINGS_FILE = 'settings.json';
const HISTORY_FILE = 'history.json';
const MAX_HISTORY_ITEMS = 500;

function getUserDataDir(): string {
  const dir = app.getPath('userData');
  if (!fs.existsSync(dir)) {
    fs.mkdirSync(dir, { recursive: true });
  }
  return dir;
}

function getSettingsPath(): string {
  return path.join(getUserDataDir(), SETTINGS_FILE);
}

function getHistoryPath(): string {
  return path.join(getUserDataDir(), HISTORY_FILE);
}

export function getDefaultSettings(): AppSettings {
  return {
    defaultOutputDir: app.getPath('downloads'),
    language: 'ar',
    theme: 'system',
    maxConcurrentDownloads: 3,
    speedLimitKbps: 0,
    clipboardMonitor: true,
    cookiesBrowser: 'none',
    defaultMode: 'video',
    defaultVideoFormat: 'mp4',
    defaultAudioFormat: 'mp3',
    defaultQuality: '1080p',
    embedThumbnail: true,
    embedMetadata: true,
    ytDlpPath: '',
    ffmpegPath: '',
  };
}

function safeReadJson<T>(filePath: string, fallback: T): T {
  try {
    if (!fs.existsSync(filePath)) {
      return fallback;
    }
    const raw = fs.readFileSync(filePath, 'utf-8');
    if (!raw.trim()) {
      return fallback;
    }
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

function safeWriteJson(filePath: string, data: unknown): void {
  const dir = path.dirname(filePath);
  if (!fs.existsSync(dir)) {
    fs.mkdirSync(dir, { recursive: true });
  }
  const json = JSON.stringify(data, null, 2);
  const tmpPath = `${filePath}.tmp`;
  try {
    fs.writeFileSync(tmpPath, json, 'utf-8');
    fs.renameSync(tmpPath, filePath);
  } catch {
    fs.writeFileSync(filePath, json, 'utf-8');
    try {
      if (fs.existsSync(tmpPath)) {
        fs.unlinkSync(tmpPath);
      }
    } catch {
      // Ignore cleanup errors
    }
  }
}

function sanitizeSettings(raw: Partial<AppSettings>): AppSettings {
  const defaults = getDefaultSettings();
  const merged: AppSettings = {
    ...defaults,
    ...raw,
  };

  if (!merged.defaultOutputDir || typeof merged.defaultOutputDir !== 'string' || !merged.defaultOutputDir.trim()) {
    merged.defaultOutputDir = defaults.defaultOutputDir;
  }

  const maxConcurrent = Number(merged.maxConcurrentDownloads);
  merged.maxConcurrentDownloads = Number.isFinite(maxConcurrent)
    ? Math.min(10, Math.max(1, Math.round(maxConcurrent)))
    : defaults.maxConcurrentDownloads;

  const speedLimit = Number(merged.speedLimitKbps);
  merged.speedLimitKbps = Number.isFinite(speedLimit) && speedLimit >= 0
    ? Math.round(speedLimit)
    : 0;

  merged.clipboardMonitor = Boolean(merged.clipboardMonitor);
  merged.embedThumbnail = Boolean(merged.embedThumbnail);
  merged.embedMetadata = Boolean(merged.embedMetadata);
  merged.ytDlpPath = typeof merged.ytDlpPath === 'string' ? merged.ytDlpPath.trim() : '';
  merged.ffmpegPath = typeof merged.ffmpegPath === 'string' ? merged.ffmpegPath.trim() : '';

  return merged;
}

let cachedSettings: AppSettings | null = null;
let cachedHistory: HistoryItem[] | null = null;

export function getSettings(): AppSettings {
  if (cachedSettings) {
    return { ...cachedSettings };
  }
  const stored = safeReadJson<Partial<AppSettings>>(getSettingsPath(), {});
  cachedSettings = sanitizeSettings(stored);
  return { ...cachedSettings };
}

export function updateSettings(partial: Partial<AppSettings>): AppSettings {
  const current = getSettings();
  const updated = sanitizeSettings({ ...current, ...partial });
  cachedSettings = updated;
  safeWriteJson(getSettingsPath(), updated);
  return { ...updated };
}

export function getHistory(): HistoryItem[] {
  if (cachedHistory) {
    return cachedHistory.map((item) => ({ ...item }));
  }
  const stored = safeReadJson<unknown>(getHistoryPath(), []);
  const list = Array.isArray(stored) ? (stored as HistoryItem[]) : [];
  cachedHistory = list
    .filter((item) => item && typeof item.id === 'string' && typeof item.url === 'string')
    .sort((a, b) => (b.completedAt ?? 0) - (a.completedAt ?? 0))
    .slice(0, MAX_HISTORY_ITEMS);
  return cachedHistory.map((item) => ({ ...item }));
}

export function addHistoryItem(item: HistoryItem): HistoryItem[] {
  const current = getHistory();
  const filtered = current.filter((existing) => existing.id !== item.id);
  const next = [{ ...item }, ...filtered].slice(0, MAX_HISTORY_ITEMS);
  cachedHistory = next;
  safeWriteJson(getHistoryPath(), next);
  return next.map((entry) => ({ ...entry }));
}

export function deleteHistoryItem(id: string): { deleted: boolean; items: HistoryItem[] } {
  const current = getHistory();
  const next = current.filter((item) => item.id !== id);
  const deleted = next.length !== current.length;
  if (deleted) {
    cachedHistory = next;
    safeWriteJson(getHistoryPath(), next);
  }
  return {
    deleted,
    items: next.map((entry) => ({ ...entry })),
  };
}

export function clearHistory(): HistoryItem[] {
  cachedHistory = [];
  safeWriteJson(getHistoryPath(), []);
  return [];
}
