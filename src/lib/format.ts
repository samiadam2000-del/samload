import type { AppLanguage, FormatOption } from '@shared/types';

export function formatBytes(bytes?: number | null): string {
  if (bytes === undefined || bytes === null || Number.isNaN(bytes) || bytes <= 0) {
    return '—';
  }
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  let value = bytes;
  let unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex += 1;
  }
  const decimals = unitIndex === 0 ? 0 : value >= 100 ? 0 : value >= 10 ? 1 : 2;
  return `${value.toFixed(decimals)} ${units[unitIndex]}`;
}

export function formatDuration(seconds?: number | null): string {
  if (seconds === undefined || seconds === null || Number.isNaN(seconds) || seconds < 0) {
    return '--:--';
  }
  const total = Math.floor(seconds);
  const hrs = Math.floor(total / 3600);
  const mins = Math.floor((total % 3600) / 60);
  const secs = total % 60;
  const pad = (n: number) => n.toString().padStart(2, '0');
  if (hrs > 0) {
    return `${pad(hrs)}:${pad(mins)}:${pad(secs)}`;
  }
  return `${pad(mins)}:${pad(secs)}`;
}

export function formatSpeed(speed?: string | null): string {
  if (!speed || !speed.trim()) return '—';
  return speed.trim();
}

export function formatDate(timestamp: number, lang: AppLanguage): string {
  try {
    const locale = lang === 'ar' ? 'ar-SA' : 'en-US';
    return new Intl.DateTimeFormat(locale, {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    }).format(new Date(timestamp));
  } catch {
    return new Date(timestamp).toLocaleString();
  }
}

export function formatCompactNumber(num?: number | null, lang: AppLanguage = 'en'): string {
  if (num === undefined || num === null || Number.isNaN(num)) return '';
  try {
    const locale = lang === 'ar' ? 'ar-EG' : 'en-US';
    return new Intl.NumberFormat(locale, {
      notation: 'compact',
      maximumFractionDigits: 1,
    }).format(num);
  } catch {
    return num.toLocaleString();
  }
}

export function isValidHttpUrl(value: string): boolean {
  const trimmed = value.trim();
  if (!trimmed) return false;
  try {
    const parsed = new URL(trimmed);
    return parsed.protocol === 'http:' || parsed.protocol === 'https:';
  } catch {
    return false;
  }
}

export function parseTimeToSeconds(timeStr: string): number | null {
  const trimmed = timeStr.trim();
  if (!trimmed) return null;
  const parts = trimmed.split(':').map((p) => Number(p));
  if (parts.some((n) => Number.isNaN(n) || n < 0)) return null;
  if (parts.length === 3) {
    return parts[0] * 3600 + parts[1] * 60 + parts[2];
  }
  if (parts.length === 2) {
    return parts[0] * 60 + parts[1];
  }
  if (parts.length === 1) {
    return parts[0];
  }
  return null;
}

export function estimateQualitySize(
  formats: FormatOption[],
  height?: number,
): number | undefined {
  if (!formats.length) return undefined;

  const audioFormats = formats.filter((f) => f.hasAudio && !f.hasVideo);
  const bestAudioSize = audioFormats.reduce<number>((max, f) => {
    const size = f.filesize ?? f.filesizeApprox ?? 0;
    return size > max ? size : max;
  }, 0);

  if (!height) {
    // Best overall video + audio estimate
    const maxVideo = formats
      .filter((f) => f.hasVideo)
      .reduce<FormatOption | null>((best, f) => {
        if (!best) return f;
        return (f.height ?? 0) > (best.height ?? 0) ? f : best;
      }, null);
    if (!maxVideo) return bestAudioSize || undefined;
    const vSize = maxVideo.filesize ?? maxVideo.filesizeApprox ?? 0;
    if (!vSize) return undefined;
    return maxVideo.hasAudio ? vSize : vSize + bestAudioSize;
  }

  const matching = formats.filter((f) => f.hasVideo && f.height === height);
  if (!matching.length) return undefined;

  // Prefer mp4 or highest filesize estimate
  const chosen =
    matching.find((f) => f.ext === 'mp4' && (f.filesize || f.filesizeApprox)) ??
    matching.find((f) => f.filesize || f.filesizeApprox) ??
    matching[0];

  const vSize = chosen.filesize ?? chosen.filesizeApprox ?? 0;
  if (!vSize) return undefined;
  return chosen.hasAudio ? vSize : vSize + bestAudioSize;
}

export function estimateBestAudioSize(formats: FormatOption[]): number | undefined {
  const audioOnly = formats.filter((f) => f.hasAudio && !f.hasVideo);
  const candidates = audioOnly.length ? audioOnly : formats.filter((f) => f.hasAudio);
  const sizes = candidates
    .map((f) => f.filesize ?? f.filesizeApprox ?? 0)
    .filter((s) => s > 0);
  if (!sizes.length) return undefined;
  return Math.max(...sizes);
}

export function extractDomain(url: string): string {
  try {
    return new URL(url).hostname.replace(/^www\./, '');
  } catch {
    return url;
  }
}
