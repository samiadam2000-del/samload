import { clipboard } from 'electron';
import type { ClipboardUrlEvent } from '../src/shared/types';

const POLL_INTERVAL_MS = 1500;

interface SiteRule {
  site: string;
  hosts: string[];
}

const SUPPORTED_SITES: SiteRule[] = [
  { site: 'YouTube', hosts: ['youtube.com', 'youtu.be', 'music.youtube.com'] },
  { site: 'TikTok', hosts: ['tiktok.com', 'vm.tiktok.com', 'vt.tiktok.com'] },
  { site: 'Instagram', hosts: ['instagram.com', 'instagr.am'] },
  { site: 'Facebook', hosts: ['facebook.com', 'fb.watch', 'fb.com'] },
  { site: 'X', hosts: ['twitter.com', 'x.com'] },
  { site: 'Twitch', hosts: ['twitch.tv', 'clips.twitch.tv'] },
  { site: 'Vimeo', hosts: ['vimeo.com'] },
  { site: 'Reddit', hosts: ['reddit.com', 'v.redd.it', 'redd.it'] },
  { site: 'Dailymotion', hosts: ['dailymotion.com', 'dai.ly'] },
  { site: 'SoundCloud', hosts: ['soundcloud.com', 'on.soundcloud.com'] },
  { site: 'Bilibili', hosts: ['bilibili.com', 'b23.tv'] },
  { site: 'Kick', hosts: ['kick.com'] },
  { site: 'Rumble', hosts: ['rumble.com'] },
  { site: 'Pinterest', hosts: ['pinterest.com', 'pin.it'] },
  { site: 'Threads', hosts: ['threads.net'] },
  { site: 'LinkedIn', hosts: ['linkedin.com'] },
];

export function matchSupportedUrl(rawText: string): { url: string; site: string } | null {
  const trimmed = rawText.trim();
  if (!trimmed || trimmed.length > 2048 || /\s/.test(trimmed)) {
    return null;
  }

  let parsed: URL;
  try {
    parsed = new URL(trimmed);
  } catch {
    return null;
  }

  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    return null;
  }

  const hostname = parsed.hostname.toLowerCase().replace(/^www\./, '').replace(/^m\./, '');
  if (!hostname) return null;

  for (const rule of SUPPORTED_SITES) {
    for (const host of rule.hosts) {
      if (hostname === host || hostname.endsWith(`.${host}`)) {
        // Ignore bare homepages with no path/query
        if (parsed.pathname === '/' && !parsed.search) {
          return null;
        }
        return { url: trimmed, site: rule.site };
      }
    }
  }

  return null;
}

export class ClipboardMonitor {
  private timer: NodeJS.Timeout | null = null;
  private lastSeenText = '';
  private lastEmittedUrl = '';
  private enabled = false;
  private onUrlDetected: (event: ClipboardUrlEvent) => void;

  constructor(onUrlDetected: (event: ClipboardUrlEvent) => void) {
    this.onUrlDetected = onUrlDetected;
  }

  public start(): void {
    if (this.timer) return;
    this.enabled = true;
    try {
      this.lastSeenText = clipboard.readText().trim();
    } catch {
      this.lastSeenText = '';
    }

    this.timer = setInterval(() => {
      if (!this.enabled) return;
      this.poll();
    }, POLL_INTERVAL_MS);
  }

  public stop(): void {
    this.enabled = false;
    if (this.timer) {
      clearInterval(this.timer);
      this.timer = null;
    }
  }

  public setEnabled(enabled: boolean): void {
    if (enabled) {
      this.start();
    } else {
      this.stop();
    }
  }

  private poll(): void {
    let text: string;
    try {
      text = clipboard.readText().trim();
    } catch {
      return;
    }

    if (!text || text === this.lastSeenText) {
      return;
    }

    this.lastSeenText = text;
    const match = matchSupportedUrl(text);
    if (!match || match.url === this.lastEmittedUrl) {
      return;
    }

    this.lastEmittedUrl = match.url;
    this.onUrlDetected({
      url: match.url,
      detectedAt: Date.now(),
      site: match.site,
    });
  }
}
