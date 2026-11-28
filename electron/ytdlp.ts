import { spawn, type ChildProcess } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import type {
  AppSettings,
  CookiesBrowser,
  DownloadRequest,
  FormatOption,
  PlaylistEntry,
  SubtitleTrack,
  ToolStatus,
  UpdateYtDlpResult,
  VideoInfo,
} from '../src/shared/types';

export const PROGRESS_PREFIX = 'SAMLOAD_PROG|';
export const FILEPATH_PREFIX = 'SAMLOAD_FILE:';

const LANGUAGE_NAMES: Record<string, string> = {
  ar: 'العربية (Arabic)',
  en: 'English',
  fr: 'Français',
  es: 'Español',
  de: 'Deutsch',
  tr: 'Türkçe',
  ru: 'Русский',
  ja: '日本語',
  ko: '한국어',
  zh: '中文',
  'zh-Hans': '中文 (简体)',
  'zh-Hant': '中文 (繁體)',
  pt: 'Português',
  it: 'Italiano',
  hi: 'हिन्दी',
  ur: 'اردو',
  fa: 'فارسی',
  id: 'Bahasa Indonesia',
  nl: 'Nederlands',
  pl: 'Polski',
};

const THUMBNAIL_SUPPORTED_FORMATS = new Set(['mp4', 'mkv', 'mp3', 'm4a']);

export function resolveYtDlpBinary(settings: AppSettings): string {
  return settings.ytDlpPath?.trim() || 'yt-dlp';
}

export function resolveFfmpegBinary(settings: AppSettings): string {
  return settings.ffmpegPath?.trim() || 'ffmpeg';
}

function createSpawnEnv(): NodeJS.ProcessEnv {
  return {
    ...process.env,
    PYTHONIOENCODING: 'utf-8',
    PYTHONUTF8: '1',
  };
}

export function spawnYtDlp(args: string[], settings: AppSettings): ChildProcess {
  const binary = resolveYtDlpBinary(settings);
  return spawn(binary, args, {
    windowsHide: true,
    shell: false,
    env: createSpawnEnv(),
  });
}

interface ExecResult {
  code: number | null;
  stdout: string;
  stderr: string;
  error?: Error;
}

function execBinary(
  binary: string,
  args: string[],
  timeoutMs = 30000
): Promise<ExecResult> {
  return new Promise((resolve) => {
    let stdout = '';
    let stderr = '';
    let settled = false;

    const child = spawn(binary, args, {
      windowsHide: true,
      shell: false,
      env: createSpawnEnv(),
    });

    const timer =
      timeoutMs > 0
        ? setTimeout(() => {
            if (!settled) {
              settled = true;
              try {
                child.kill();
              } catch {
                // ignore
              }
              resolve({
                code: -1,
                stdout,
                stderr: stderr || `Command timed out after ${timeoutMs}ms`,
                error: new Error(`Command timed out after ${timeoutMs}ms`),
              });
            }
          }, timeoutMs)
        : null;

    child.stdout?.setEncoding('utf-8');
    child.stderr?.setEncoding('utf-8');

    child.stdout?.on('data', (chunk: string) => {
      stdout += chunk;
    });

    child.stderr?.on('data', (chunk: string) => {
      stderr += chunk;
    });

    child.on('error', (error) => {
      if (timer) clearTimeout(timer);
      if (!settled) {
        settled = true;
        resolve({ code: null, stdout, stderr, error });
      }
    });

    child.on('close', (code) => {
      if (timer) clearTimeout(timer);
      if (!settled) {
        settled = true;
        resolve({ code, stdout, stderr });
      }
    });
  });
}

async function resolveExecutablePath(binary: string): Promise<string | undefined> {
  if (path.isAbsolute(binary) || binary.includes('\\') || binary.includes('/')) {
    return fs.existsSync(binary) ? binary : undefined;
  }
  const locator = process.platform === 'win32' ? 'where' : 'which';
  const res = await execBinary(locator, [binary], 5000);
  if (res.code === 0 && res.stdout.trim()) {
    return res.stdout.trim().split(/\r?\n/)[0]?.trim();
  }
  return undefined;
}

export async function getToolStatus(settings: AppSettings): Promise<ToolStatus> {
  const ytDlpBin = resolveYtDlpBinary(settings);
  const ffmpegBin = resolveFfmpegBinary(settings);

  const [ytRes, ffRes, ytResolvedPath, ffResolvedPath] = await Promise.all([
    execBinary(ytDlpBin, ['--version'], 25000),
    execBinary(ffmpegBin, ['-version'], 25000),
    resolveExecutablePath(ytDlpBin),
    resolveExecutablePath(ffmpegBin),
  ]);

  const ytDlpFound = !ytRes.error && ytRes.code === 0;
  const ytDlpVersion = ytDlpFound
    ? ytRes.stdout.trim().split(/\r?\n/)[0]?.trim() || null
    : null;

  const ffmpegFound = !ffRes.error && ffRes.code === 0;
  let ffmpegVersion: string | null = null;
  if (ffmpegFound) {
    const firstLine = ffRes.stdout.trim().split(/\r?\n/)[0] || '';
    const match = firstLine.match(/ffmpeg\s+version\s+([^\s]+)/i);
    ffmpegVersion = match ? match[1] : firstLine.trim() || null;
  }

  return {
    ytDlpVersion,
    ffmpegVersion,
    ytDlpFound,
    ffmpegFound,
    ytDlpPath: ytDlpFound ? ytResolvedPath || ytDlpBin : undefined,
    ffmpegPath: ffmpegFound ? ffResolvedPath || ffmpegBin : undefined,
  };
}

export async function updateYtDlp(settings: AppSettings): Promise<UpdateYtDlpResult> {
  const ytDlpBin = resolveYtDlpBinary(settings);
  const res = await execBinary(ytDlpBin, ['-U'], 120000);

  if (res.error) {
    return {
      success: false,
      message: res.error.message || 'Failed to execute yt-dlp.',
      version: null,
    };
  }

  const combined = [res.stdout.trim(), res.stderr.trim()].filter(Boolean).join('\n');
  const versionRes = await execBinary(ytDlpBin, ['--version'], 25000);
  const version =
    !versionRes.error && versionRes.code === 0
      ? versionRes.stdout.trim().split(/\r?\n/)[0]?.trim() || null
      : null;

  return {
    success: res.code === 0,
    message: combined || (res.code === 0 ? 'yt-dlp is up to date.' : `yt-dlp exited with code ${res.code}`),
    version,
  };
}

function isLikelyPlaylistUrl(url: string): boolean {
  try {
    const parsed = new URL(url);
    const host = parsed.hostname.toLowerCase();
    const pathname = parsed.pathname.toLowerCase();

    if (parsed.searchParams.has('list')) {
      return true;
    }
    if (pathname.includes('/playlist') || pathname.includes('/sets/') || pathname.includes('/album/')) {
      return true;
    }
    if ((host.includes('youtube.com') || host.includes('youtu.be')) && /\/(@[^/]+|channel\/[^/]+|c\/[^/]+)\/(videos|playlists|shorts)/.test(pathname)) {
      return true;
    }
    return false;
  } catch {
    return false;
  }
}

interface RawYtDlpFormat {
  format_id?: string;
  ext?: string;
  resolution?: string;
  height?: number | null;
  width?: number | null;
  fps?: number | null;
  vcodec?: string | null;
  acodec?: string | null;
  abr?: number | null;
  tbr?: number | null;
  filesize?: number | null;
  filesize_approx?: number | null;
  format_note?: string | null;
}

interface RawYtDlpSubtitle {
  ext?: string;
  name?: string;
}

interface RawYtDlpEntry {
  id?: string;
  title?: string;
  url?: string;
  webpage_url?: string;
  duration?: number | null;
  thumbnail?: string | null;
  thumbnails?: Array<{ url?: string }>;
  uploader?: string | null;
  channel?: string | null;
}

interface RawYtDlpJson {
  _type?: string;
  id?: string;
  title?: string;
  webpage_url?: string;
  original_url?: string;
  uploader?: string | null;
  channel?: string | null;
  duration?: number | null;
  thumbnail?: string | null;
  thumbnails?: Array<{ url?: string }>;
  extractor?: string;
  extractor_key?: string;
  upload_date?: string;
  view_count?: number | null;
  description?: string | null;
  is_live?: boolean | null;
  playlist_count?: number | null;
  entries?: RawYtDlpEntry[];
  formats?: RawYtDlpFormat[];
  subtitles?: Record<string, RawYtDlpSubtitle[]>;
  automatic_captions?: Record<string, RawYtDlpSubtitle[]>;
}

function estimateBytes(fmt: RawYtDlpFormat, duration?: number): { filesize?: number; filesizeApprox?: number } {
  const exact = typeof fmt.filesize === 'number' && fmt.filesize > 0 ? fmt.filesize : undefined;
  let approx =
    typeof fmt.filesize_approx === 'number' && fmt.filesize_approx > 0
      ? fmt.filesize_approx
      : undefined;

  if (!exact && !approx && typeof fmt.tbr === 'number' && fmt.tbr > 0 && duration && duration > 0) {
    approx = Math.round((fmt.tbr * 1000 * duration) / 8);
  }

  return { filesize: exact, filesizeApprox: approx };
}

function extractFormats(
  rawFormats: RawYtDlpFormat[] | undefined,
  duration?: number
): { formats: FormatOption[]; availableHeights: number[] } {
  if (!Array.isArray(rawFormats) || rawFormats.length === 0) {
    return { formats: [], availableHeights: [] };
  }

  const audioOnlyFormats: FormatOption[] = [];
  const videoByHeight = new Map<number, FormatOption>();

  // First pass: find audio-only formats and best audio size for merged video estimation
  let bestAudioSize = 0;
  for (const raw of rawFormats) {
    if (!raw.format_id) continue;
    const hasVideo = Boolean(raw.vcodec && raw.vcodec !== 'none');
    const hasAudio = Boolean(raw.acodec && raw.acodec !== 'none');

    if (!hasVideo && hasAudio) {
      const { filesize, filesizeApprox } = estimateBytes(raw, duration);
      const size = filesize ?? filesizeApprox ?? 0;
      if (size > bestAudioSize) {
        bestAudioSize = size;
      }

      audioOnlyFormats.push({
        formatId: raw.format_id,
        ext: raw.ext || 'm4a',
        resolution: 'audio',
        acodec: raw.acodec || undefined,
        abr: typeof raw.abr === 'number' ? Math.round(raw.abr) : undefined,
        tbr: typeof raw.tbr === 'number' ? Math.round(raw.tbr) : undefined,
        filesize,
        filesizeApprox,
        formatNote: raw.format_note || undefined,
        hasVideo: false,
        hasAudio: true,
      });
    }
  }

  // Second pass: deduplicate video formats by height
  for (const raw of rawFormats) {
    if (!raw.format_id) continue;
    const hasVideo = Boolean(raw.vcodec && raw.vcodec !== 'none');
    const hasAudio = Boolean(raw.acodec && raw.acodec !== 'none');
    const height = typeof raw.height === 'number' && raw.height > 0 ? raw.height : 0;

    if (!hasVideo || height <= 0) continue;

    const { filesize, filesizeApprox } = estimateBytes(raw, duration);
    const mergedSize =
      hasAudio
        ? filesize
        : undefined;
    const mergedApprox =
      hasAudio
        ? filesizeApprox
        : (filesize ?? filesizeApprox)
          ? (filesize ?? filesizeApprox ?? 0) + bestAudioSize
          : undefined;

    const candidate: FormatOption = {
      formatId: raw.format_id,
      ext: raw.ext || 'mp4',
      resolution: `${height}p`,
      height,
      width: typeof raw.width === 'number' && raw.width > 0 ? raw.width : undefined,
      fps: typeof raw.fps === 'number' && raw.fps > 0 ? Math.round(raw.fps) : undefined,
      vcodec: raw.vcodec || undefined,
      acodec: hasAudio ? raw.acodec || undefined : undefined,
      tbr: typeof raw.tbr === 'number' ? Math.round(raw.tbr) : undefined,
      filesize: mergedSize,
      filesizeApprox: mergedApprox,
      formatNote: raw.format_note || undefined,
      hasVideo: true,
      hasAudio,
    };

    const existing = videoByHeight.get(height);
    if (!existing) {
      videoByHeight.set(height, candidate);
    } else {
      const candidateScore = scoreVideoFormat(candidate);
      const existingScore = scoreVideoFormat(existing);
      if (candidateScore > existingScore) {
        videoByHeight.set(height, candidate);
      }
    }
  }

  const sortedVideo = Array.from(videoByHeight.values()).sort(
    (a, b) => (b.height ?? 0) - (a.height ?? 0)
  );

  // Deduplicate audio formats by ext + rounded abr, sorted descending by abr/tbr
  const audioDedup = new Map<string, FormatOption>();
  for (const audio of audioOnlyFormats) {
    const bitrate = audio.abr ?? audio.tbr ?? 0;
    const key = `${audio.ext}-${Math.round(bitrate / 16) * 16}`;
    const existing = audioDedup.get(key);
    if (!existing || (bitrate > (existing.abr ?? existing.tbr ?? 0))) {
      audioDedup.set(key, audio);
    }
  }

  const sortedAudio = Array.from(audioDedup.values())
    .sort((a, b) => (b.abr ?? b.tbr ?? 0) - (a.abr ?? a.tbr ?? 0))
    .slice(0, 5);

  const availableHeights = sortedVideo
    .map((f) => f.height)
    .filter((h): h is number => typeof h === 'number' && h > 0);

  return {
    formats: [...sortedVideo, ...sortedAudio],
    availableHeights,
  };
}

function scoreVideoFormat(fmt: FormatOption): number {
  let score = 0;
  if (fmt.ext === 'mp4') score += 30;
  if (fmt.vcodec?.startsWith('avc1') || fmt.vcodec?.startsWith('h264')) score += 20;
  if (fmt.hasAudio) score += 10;
  if (fmt.filesize || fmt.filesizeApprox) score += 15;
  if (fmt.fps && fmt.fps >= 50) score += 5;
  if (fmt.tbr) score += Math.min(20, fmt.tbr / 1000);
  return score;
}

function getSubtitlePriority(track: SubtitleTrack): number {
  const lower = track.lang.toLowerCase();
  if (lower === 'ar') return track.isAuto ? 1 : 0;
  if (lower.startsWith('ar-')) return track.isAuto ? 3 : 2;
  if (lower === 'en') return track.isAuto ? 5 : 4;
  if (lower.startsWith('en-')) return track.isAuto ? 7 : 6;
  return track.isAuto ? 20 : 10;
}

function extractSubtitles(
  manual?: Record<string, RawYtDlpSubtitle[]>,
  auto?: Record<string, RawYtDlpSubtitle[]>
): SubtitleTrack[] {
  const tracksByLang = new Map<string, SubtitleTrack>();

  const addSource = (source: Record<string, RawYtDlpSubtitle[]> | undefined, isAuto: boolean) => {
    if (!source || typeof source !== 'object') return;
    for (const [lang, entries] of Object.entries(source)) {
      if (!lang || lang === 'live_chat') continue;
      if (tracksByLang.has(lang)) continue; // prefer manual over auto
      const first = Array.isArray(entries) ? entries[0] : undefined;
      const baseLang = lang.split('-')[0];
      const name = first?.name || LANGUAGE_NAMES[lang] || LANGUAGE_NAMES[baseLang] || lang.toUpperCase();
      tracksByLang.set(lang, {
        lang,
        name,
        ext: first?.ext,
        isAuto,
      });
    }
  };

  addSource(manual, false);
  addSource(auto, true);

  return Array.from(tracksByLang.values()).sort((a, b) => {
    const pDiff = getSubtitlePriority(a) - getSubtitlePriority(b);
    if (pDiff !== 0) return pDiff;
    return a.lang.localeCompare(b.lang);
  });
}

function pickThumbnail(data: { thumbnail?: string | null; thumbnails?: Array<{ url?: string }> }): string | undefined {
  if (data.thumbnail) return data.thumbnail;
  if (Array.isArray(data.thumbnails) && data.thumbnails.length > 0) {
    for (let i = data.thumbnails.length - 1; i >= 0; i--) {
      if (data.thumbnails[i]?.url) return data.thumbnails[i].url;
    }
  }
  return undefined;
}

function buildEntryUrl(entry: RawYtDlpEntry, parentExtractor?: string): string {
  if (entry.webpage_url) return entry.webpage_url;
  if (entry.url && /^https?:\/\//i.test(entry.url)) return entry.url;
  if (entry.id && parentExtractor?.toLowerCase().includes('youtube')) {
    return `https://www.youtube.com/watch?v=${entry.id}`;
  }
  return entry.url || '';
}

function mapJsonToVideoInfo(data: RawYtDlpJson, originalUrl: string): VideoInfo {
  const isPlaylist = data._type === 'playlist' && Array.isArray(data.entries);
  const duration = typeof data.duration === 'number' && data.duration > 0 ? data.duration : undefined;

  if (isPlaylist) {
    const rawEntries = (data.entries || []).filter(Boolean);
    const entries: PlaylistEntry[] = rawEntries.map((entry, idx) => ({
      index: idx + 1,
      id: entry.id || `${idx + 1}`,
      title: entry.title || `Video ${idx + 1}`,
      url: buildEntryUrl(entry, data.extractor || data.extractor_key),
      duration: typeof entry.duration === 'number' && entry.duration > 0 ? entry.duration : undefined,
      thumbnail: pickThumbnail(entry),
      uploader: entry.uploader || entry.channel || data.uploader || data.channel || undefined,
    }));

    return {
      id: data.id || 'playlist',
      url: originalUrl,
      webpageUrl: data.webpage_url || originalUrl,
      title: data.title || 'Playlist',
      uploader: data.uploader || data.channel || undefined,
      channel: data.channel || undefined,
      thumbnail: pickThumbnail(data) || entries[0]?.thumbnail,
      extractor: data.extractor || undefined,
      extractorKey: data.extractor_key || undefined,
      isPlaylist: true,
      playlistCount: data.playlist_count ?? entries.length,
      playlistTitle: data.title || 'Playlist',
      entries,
      formats: [],
      subtitles: [],
      availableHeights: [2160, 1440, 1080, 720, 480, 360],
    };
  }

  const { formats, availableHeights } = extractFormats(data.formats, duration);
  const subtitles = extractSubtitles(data.subtitles, data.automatic_captions);

  return {
    id: data.id || 'video',
    url: originalUrl,
    webpageUrl: data.webpage_url || originalUrl,
    title: data.title || 'Untitled Video',
    uploader: data.uploader || data.channel || undefined,
    channel: data.channel || undefined,
    duration,
    thumbnail: pickThumbnail(data),
    extractor: data.extractor || undefined,
    extractorKey: data.extractor_key || undefined,
    uploadDate: data.upload_date || undefined,
    viewCount: typeof data.view_count === 'number' ? data.view_count : undefined,
    description: data.description || undefined,
    isLive: Boolean(data.is_live),
    isPlaylist: false,
    formats,
    subtitles,
    availableHeights: availableHeights.length > 0 ? availableHeights : [1080, 720, 480, 360],
  };
}

function buildAnalyzeArgs(
  url: string,
  settings: AppSettings,
  cookiesBrowser: CookiesBrowser | undefined,
  flatPlaylist: boolean
): string[] {
  const args: string[] = ['--dump-single-json', '--no-warnings', '--skip-download'];

  if (flatPlaylist) {
    args.push('--flat-playlist');
  } else {
    args.push('--no-playlist');
  }

  const browser = cookiesBrowser ?? settings.cookiesBrowser;
  if (browser && browser !== 'none') {
    args.push('--cookies-from-browser', browser);
  }

  if (settings.ffmpegPath?.trim()) {
    args.push('--ffmpeg-location', settings.ffmpegPath.trim());
  }

  args.push('--', url);
  return args;
}

export async function analyzeUrl(
  url: string,
  settings: AppSettings,
  cookiesBrowser?: CookiesBrowser
): Promise<VideoInfo> {
  const trimmedUrl = url.trim();
  if (!trimmedUrl) {
    throw new Error('URL is required.');
  }

  const ytDlpBin = resolveYtDlpBinary(settings);
  const tryPlaylistFirst = isLikelyPlaylistUrl(trimmedUrl);

  const runAnalyze = async (flatPlaylist: boolean): Promise<RawYtDlpJson> => {
    const args = buildAnalyzeArgs(trimmedUrl, settings, cookiesBrowser, flatPlaylist);
    const res = await execBinary(ytDlpBin, args, 60000);

    if (res.error) {
      if ((res.error as NodeJS.ErrnoException).code === 'ENOENT') {
        throw new Error('yt-dlp executable was not found. Please install yt-dlp or configure its path in Settings.');
      }
      throw new Error(res.error.message || 'Failed to run yt-dlp.');
    }

    if (res.code !== 0) {
      const errMsg = res.stderr.trim() || res.stdout.trim() || `yt-dlp exited with code ${res.code}`;
      throw new Error(errMsg);
    }

    const jsonLine = res.stdout.trim();
    if (!jsonLine) {
      throw new Error('yt-dlp returned empty metadata.');
    }

    try {
      return JSON.parse(jsonLine) as RawYtDlpJson;
    } catch {
      // Sometimes warnings sneak into stdout before JSON; try last line
      const lines = jsonLine.split(/\r?\n/).filter((l) => l.trim().startsWith('{'));
      const lastJson = lines[lines.length - 1];
      if (!lastJson) {
        throw new Error('Failed to parse yt-dlp metadata JSON.');
      }
      return JSON.parse(lastJson) as RawYtDlpJson;
    }
  };

  if (tryPlaylistFirst) {
    const data = await runAnalyze(true);
    if (data._type === 'playlist' && Array.isArray(data.entries) && data.entries.length > 1) {
      return mapJsonToVideoInfo(data, trimmedUrl);
    }
    // Single video inside a playlist param or non-playlist: fetch full metadata
    const fullData = await runAnalyze(false);
    return mapJsonToVideoInfo(fullData, trimmedUrl);
  }

  const data = await runAnalyze(false);
  return mapJsonToVideoInfo(data, trimmedUrl);
}

function parseQualityHeight(quality: string): number | null {
  const q = (quality || '').trim().toLowerCase();
  if (!q || q === 'best' || q === 'auto' || q === 'highest') {
    return null;
  }
  if (q.includes('8k')) return 4320;
  if (q.includes('4k')) return 2160;
  if (q.includes('2k')) return 1440;
  const match = q.match(/(\d{3,4})p?/);
  if (match) {
    const height = parseInt(match[1], 10);
    if (Number.isFinite(height) && height >= 144) {
      return height;
    }
  }
  return null;
}

export function buildDownloadArgs(request: DownloadRequest, settings: AppSettings): string[] {
  const outputDir = request.outputDir?.trim() || settings.defaultOutputDir;
  const outputTemplate = path.join(outputDir, '%(title).180B [%(id)s].%(ext)s');

  const args: string[] = [
    '-c',
    '--newline',
    '--no-simulate',
    '--no-quiet',
    '--progress',
    '--no-warnings',
    '--windows-filenames',
    '--progress-template',
    `download:${PROGRESS_PREFIX}%(progress._percent_str)s|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress._speed_str)s|%(progress._eta_str)s`,
    '--print',
    `after_move:${FILEPATH_PREFIX}%(filepath)s`,
    '-o',
    outputTemplate,
  ];

  if (settings.ffmpegPath?.trim()) {
    args.push('--ffmpeg-location', settings.ffmpegPath.trim());
  }

  if (request.mode === 'audio') {
    args.push('-f', 'bestaudio/best', '-x', '--audio-format', request.format, '--audio-quality', '0');
  } else {
    const maxHeight = parseQualityHeight(request.quality);
    const formatSelector = maxHeight
      ? `bestvideo[height<=${maxHeight}]+bestaudio/best[height<=${maxHeight}]/best`
      : 'bestvideo+bestaudio/best';
    args.push('-f', formatSelector, '--merge-output-format', request.format);
  }

  const embedThumbnail = request.embedThumbnail ?? settings.embedThumbnail;
  if (embedThumbnail && THUMBNAIL_SUPPORTED_FORMATS.has(request.format)) {
    args.push('--embed-thumbnail', '--convert-thumbnails', 'jpg');
  }

  const embedMetadata = request.embedMetadata ?? settings.embedMetadata;
  if (embedMetadata) {
    args.push('--embed-metadata');
  }

  if (request.subtitleLang && request.subtitleLang !== 'none') {
    args.push('--write-subs', '--write-auto-subs', '--sub-langs', request.subtitleLang);
    if (request.embedSubtitles && request.mode === 'video') {
      args.push('--embed-subs');
    }
  }

  const clipStart = request.clipStart?.trim();
  const clipEnd = request.clipEnd?.trim();
  if (clipStart || clipEnd) {
    args.push('--download-sections', `*${clipStart || '0:00'}-${clipEnd || 'inf'}`, '--force-keyframes-at-cuts');
  }

  if (request.playlistItems?.trim()) {
    args.push('--yes-playlist', '--playlist-items', request.playlistItems.trim());
  } else {
    args.push('--no-playlist');
  }

  const browser = request.cookiesBrowser ?? settings.cookiesBrowser;
  if (browser && browser !== 'none') {
    args.push('--cookies-from-browser', browser);
  }

  if (settings.speedLimitKbps > 0) {
    args.push('--limit-rate', `${Math.floor(settings.speedLimitKbps)}K`);
  }

  args.push('--', request.url.trim());
  return args;
}

export interface ParsedProgress {
  progress: number;
  downloadedBytes?: number;
  totalBytes?: number;
  speed?: string;
  eta?: string;
}

function parseNumericField(raw: string | undefined): number | undefined {
  if (!raw) return undefined;
  const trimmed = raw.trim();
  if (!trimmed || trimmed === 'NA' || trimmed === 'None') return undefined;
  const num = Number(trimmed);
  return Number.isFinite(num) && num >= 0 ? num : undefined;
}

function parseStringField(raw: string | undefined): string | undefined {
  if (!raw) return undefined;
  const trimmed = raw.trim();
  if (!trimmed || trimmed === 'NA' || trimmed === 'None' || trimmed === 'Unknown') return undefined;
  return trimmed;
}

export function parseProgressLine(line: string): ParsedProgress | null {
  if (line.startsWith(PROGRESS_PREFIX)) {
    const payload = line.slice(PROGRESS_PREFIX.length);
    const [percentStr, downloadedStr, totalStr, totalEstStr, speedStr, etaStr] = payload.split('|');

    const cleanedPercent = (percentStr || '').replace('%', '').trim();
    const parsedPercent = Number(cleanedPercent);
    const downloadedBytes = parseNumericField(downloadedStr);
    const totalBytes = parseNumericField(totalStr) ?? parseNumericField(totalEstStr);

    let progress = Number.isFinite(parsedPercent) ? parsedPercent : 0;
    if ((!Number.isFinite(parsedPercent) || progress === 0) && downloadedBytes && totalBytes && totalBytes > 0) {
      progress = (downloadedBytes / totalBytes) * 100;
    }

    return {
      progress: Math.min(100, Math.max(0, Math.round(progress * 10) / 10)),
      downloadedBytes,
      totalBytes,
      speed: parseStringField(speedStr),
      eta: parseStringField(etaStr),
    };
  }

  // Fallback for standard yt-dlp progress line
  const fallbackMatch = line.match(
    /^\[download\]\s+(\d+(?:\.\d+)?)%\s+of\s+~?([^\s]+)(?:\s+at\s+([^\s]+))?(?:\s+ETA\s+([^\s]+))?/
  );
  if (fallbackMatch) {
    const progress = Number(fallbackMatch[1]);
    return {
      progress: Number.isFinite(progress) ? Math.min(100, Math.max(0, Math.round(progress * 10) / 10)) : 0,
      speed: parseStringField(fallbackMatch[3]),
      eta: parseStringField(fallbackMatch[4]),
    };
  }

  return null;
}

export function isMergingLine(line: string): boolean {
  return (
    line.startsWith('[Merger]') ||
    line.startsWith('[ExtractAudio]') ||
    line.startsWith('[VideoRemuxer]') ||
    line.startsWith('[EmbedThumbnail]') ||
    line.startsWith('[Metadata]') ||
    line.startsWith('[EmbedSubtitle]') ||
    line.startsWith('[Fixup')
  );
}
