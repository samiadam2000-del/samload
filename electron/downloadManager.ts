import { spawn, type ChildProcess } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import type {
  DownloadRequest,
  DownloadTask,
  HistoryItem,
} from '../src/shared/types';
import { addHistoryItem, getSettings } from './store';
import {
  buildDownloadArgs,
  FILEPATH_PREFIX,
  isMergingLine,
  parseProgressLine,
  spawnYtDlp,
} from './ytdlp';

export interface DownloadManagerCallbacks {
  onDownloadUpdate: (task: DownloadTask) => void;
  onQueueSync: (tasks: DownloadTask[]) => void;
  onHistoryUpdate: (items: HistoryItem[]) => void;
}

const PROGRESS_THROTTLE_MS = 150;

function killProcessTree(child: ChildProcess): Promise<void> {
  return new Promise((resolve) => {
    const pid = child.pid;
    if (!pid) {
      resolve();
      return;
    }

    if (process.platform === 'win32') {
      const killer = spawn('taskkill', ['/pid', String(pid), '/T', '/F'], {
        windowsHide: true,
        shell: false,
      });
      killer.on('close', () => resolve());
      killer.on('error', () => {
        try {
          child.kill();
        } catch {
          // ignore
        }
        resolve();
      });
    } else {
      try {
        child.kill('SIGTERM');
      } catch {
        // ignore
      }
      resolve();
    }
  });
}

function cloneTask(task: DownloadTask): DownloadTask {
  return {
    ...task,
    request: { ...task.request },
  };
}

export class DownloadManager {
  private tasks: DownloadTask[] = [];
  private activeProcesses = new Map<string, ChildProcess>();
  private lastEmitTime = new Map<string, number>();
  private callbacks: DownloadManagerCallbacks;

  constructor(callbacks: DownloadManagerCallbacks) {
    this.callbacks = callbacks;
  }

  public getQueue(): DownloadTask[] {
    return this.tasks.map(cloneTask);
  }

  public enqueue(request: DownloadRequest): DownloadTask {
    const task = this.createTask(request);
    this.tasks.push(task);
    this.emitQueueSync();
    this.processQueue();
    return cloneTask(task);
  }

  public enqueueBatch(requests: DownloadRequest[]): DownloadTask[] {
    const created = requests.map((req) => this.createTask(req));
    this.tasks.push(...created);
    this.emitQueueSync();
    this.processQueue();
    return created.map(cloneTask);
  }

  public async pause(taskId: string): Promise<boolean> {
    const task = this.findTask(taskId);
    if (!task) return false;

    if (task.status === 'queued') {
      task.status = 'paused';
      this.emitTaskUpdate(task, true);
      this.emitQueueSync();
      return true;
    }

    if (task.status === 'fetching' || task.status === 'downloading' || task.status === 'merging') {
      task.status = 'paused';
      task.speed = undefined;
      task.eta = undefined;

      const child = this.activeProcesses.get(taskId);
      if (child) {
        this.activeProcesses.delete(taskId);
        await killProcessTree(child);
      }

      this.emitTaskUpdate(task, true);
      this.emitQueueSync();
      this.processQueue();
      return true;
    }

    return false;
  }

  public async resume(taskId: string): Promise<boolean> {
    const task = this.findTask(taskId);
    if (!task || task.status !== 'paused') return false;

    task.status = 'queued';
    task.error = undefined;
    this.emitTaskUpdate(task, true);
    this.emitQueueSync();
    this.processQueue();
    return true;
  }

  public async cancel(taskId: string): Promise<boolean> {
    const task = this.findTask(taskId);
    if (!task) return false;

    if (
      task.status === 'queued' ||
      task.status === 'paused' ||
      task.status === 'fetching' ||
      task.status === 'downloading' ||
      task.status === 'merging'
    ) {
      task.status = 'cancelled';
      task.speed = undefined;
      task.eta = undefined;

      const child = this.activeProcesses.get(taskId);
      if (child) {
        this.activeProcesses.delete(taskId);
        await killProcessTree(child);
      }

      this.emitTaskUpdate(task, true);
      this.emitQueueSync();
      this.processQueue();
      return true;
    }

    return false;
  }

  public async retry(taskId: string): Promise<DownloadTask | null> {
    const task = this.findTask(taskId);
    if (!task) return null;

    if (task.status !== 'failed' && task.status !== 'cancelled') {
      return null;
    }

    task.status = 'queued';
    task.progress = 0;
    task.error = undefined;
    task.speed = undefined;
    task.eta = undefined;
    task.downloadedBytes = undefined;
    task.totalBytes = undefined;
    task.completedAt = undefined;

    this.emitTaskUpdate(task, true);
    this.emitQueueSync();
    this.processQueue();
    return cloneTask(task);
  }

  public clearCompleted(): void {
    const before = this.tasks.length;
    this.tasks = this.tasks.filter(
      (task) =>
        task.status !== 'completed' &&
        task.status !== 'cancelled' &&
        task.status !== 'failed'
    );
    if (this.tasks.length !== before) {
      this.emitQueueSync();
    }
  }

  public onSettingsChanged(): void {
    this.processQueue();
  }

  public async shutdown(): Promise<void> {
    const kills: Promise<void>[] = [];
    for (const [taskId, child] of this.activeProcesses.entries()) {
      const task = this.findTask(taskId);
      if (task && (task.status === 'fetching' || task.status === 'downloading' || task.status === 'merging')) {
        task.status = 'paused';
      }
      kills.push(killProcessTree(child));
    }
    this.activeProcesses.clear();
    await Promise.all(kills);
  }

  private createTask(request: DownloadRequest): DownloadTask {
    const settings = getSettings();
    return {
      id: crypto.randomUUID(),
      request: {
        ...request,
        outputDir: request.outputDir?.trim() || settings.defaultOutputDir,
      },
      status: 'queued',
      progress: 0,
      createdAt: Date.now(),
    };
  }

  private findTask(taskId: string): DownloadTask | undefined {
    return this.tasks.find((t) => t.id === taskId);
  }

  private processQueue(): void {
    const settings = getSettings();
    const maxConcurrent = Math.max(1, settings.maxConcurrentDownloads);

    while (this.activeProcesses.size < maxConcurrent) {
      const nextTask = this.tasks.find((t) => t.status === 'queued');
      if (!nextTask) break;
      this.startTask(nextTask);
    }
  }

  private startTask(task: DownloadTask): void {
    const settings = getSettings();
    const outputDir = task.request.outputDir?.trim() || settings.defaultOutputDir;

    try {
      if (!fs.existsSync(outputDir)) {
        fs.mkdirSync(outputDir, { recursive: true });
      }
    } catch (err) {
      task.status = 'failed';
      task.error = `Cannot access output directory: ${(err as Error).message}`;
      this.emitTaskUpdate(task, true);
      this.emitQueueSync();
      this.processQueue();
      return;
    }

    task.status = 'fetching';
    task.error = undefined;
    this.emitTaskUpdate(task, true);

    const args = buildDownloadArgs(task.request, settings);
    const child = spawnYtDlp(args, settings);
    this.activeProcesses.set(task.id, child);

    let stdoutBuffer = '';
    let stderrBuffer = '';
    const recentErrors: string[] = [];

    const handleLine = (rawLine: string, isStderr: boolean) => {
      const line = rawLine.trim();
      if (!line) return;

      if (task.status === 'paused' || task.status === 'cancelled') {
        return;
      }

      if (line.startsWith(FILEPATH_PREFIX)) {
        const finalPath = line.slice(FILEPATH_PREFIX.length).trim();
        if (finalPath) {
          task.filePath = finalPath;
        }
        return;
      }

      const parsedProgress = parseProgressLine(line);
      if (parsedProgress) {
        if (task.status !== 'merging') {
          task.status = 'downloading';
        }
        task.progress = parsedProgress.progress;
        if (parsedProgress.downloadedBytes !== undefined) {
          task.downloadedBytes = parsedProgress.downloadedBytes;
        }
        if (parsedProgress.totalBytes !== undefined) {
          task.totalBytes = parsedProgress.totalBytes;
        }
        task.speed = parsedProgress.speed;
        task.eta = parsedProgress.eta;
        this.emitTaskUpdate(task, false);
        return;
      }

      if (isMergingLine(line)) {
        task.status = 'merging';
        if (task.progress < 99) {
          task.progress = 99;
        }
        task.speed = undefined;
        task.eta = undefined;

        const mergerMatch = line.match(/Merging formats into "(.+)"$/);
        if (mergerMatch?.[1]) {
          task.filePath = mergerMatch[1];
        }
        const extractMatch = line.match(/^\[ExtractAudio\]\s+Destination:\s+(.+)$/);
        if (extractMatch?.[1]) {
          task.filePath = extractMatch[1].trim();
        }

        this.emitTaskUpdate(task, true);
        return;
      }

      const destMatch = line.match(/^\[download\]\s+Destination:\s+(.+)$/);
      if (destMatch?.[1] && !task.filePath) {
        task.filePath = destMatch[1].trim();
        return;
      }

      const alreadyMatch = line.match(/^\[download\]\s+(.+)\s+has already been downloaded$/);
      if (alreadyMatch?.[1]) {
        task.filePath = alreadyMatch[1].trim();
        task.progress = 100;
        this.emitTaskUpdate(task, false);
        return;
      }

      if (isStderr || line.startsWith('ERROR:')) {
        recentErrors.push(line);
        if (recentErrors.length > 5) {
          recentErrors.shift();
        }
      }
    };

    child.stdout?.setEncoding('utf-8');
    child.stderr?.setEncoding('utf-8');

    child.stdout?.on('data', (chunk: string) => {
      stdoutBuffer += chunk;
      const lines = stdoutBuffer.split(/\r?\n/);
      stdoutBuffer = lines.pop() ?? '';
      for (const line of lines) {
        handleLine(line, false);
      }
    });

    child.stderr?.on('data', (chunk: string) => {
      stderrBuffer += chunk;
      const lines = stderrBuffer.split(/\r?\n/);
      stderrBuffer = lines.pop() ?? '';
      for (const line of lines) {
        handleLine(line, true);
      }
    });

    child.on('error', (err) => {
      this.activeProcesses.delete(task.id);
      if (task.status === 'paused' || task.status === 'cancelled') {
        return;
      }
      const isNotFound = (err as NodeJS.ErrnoException).code === 'ENOENT';
      task.status = 'failed';
      task.speed = undefined;
      task.eta = undefined;
      task.error = isNotFound
        ? 'yt-dlp executable was not found. Please install yt-dlp or configure its path in Settings.'
        : err.message;
      this.emitTaskUpdate(task, true);
      this.emitQueueSync();
      this.processQueue();
    });

    child.on('close', (code) => {
      // Flush remaining buffered output
      if (stdoutBuffer.trim()) handleLine(stdoutBuffer, false);
      if (stderrBuffer.trim()) handleLine(stderrBuffer, true);

      this.activeProcesses.delete(task.id);
      this.lastEmitTime.delete(task.id);

      // Respect user-initiated pause/cancel
      if (task.status === 'paused' || task.status === 'cancelled') {
        this.emitTaskUpdate(task, true);
        this.emitQueueSync();
        this.processQueue();
        return;
      }

      if (code === 0) {
        task.status = 'completed';
        task.progress = 100;
        task.speed = undefined;
        task.eta = undefined;
        task.completedAt = Date.now();

        let fileSize = task.totalBytes;
        if (task.filePath && fs.existsSync(task.filePath)) {
          try {
            const stat = fs.statSync(task.filePath);
            if (stat.isFile()) {
              fileSize = stat.size;
              task.totalBytes = stat.size;
              task.downloadedBytes = stat.size;
            }
          } catch {
            // ignore stat error
          }
        }

        const historyItem: HistoryItem = {
          id: task.id,
          url: task.request.url,
          title:
            task.request.title ||
            (task.filePath ? path.basename(task.filePath, path.extname(task.filePath)) : task.request.url),
          thumbnail: task.request.thumbnail,
          uploader: task.request.uploader,
          extractor: task.request.extractor,
          mode: task.request.mode,
          format: task.request.format,
          quality: task.request.quality,
          filePath: task.filePath || outputDir,
          fileSize,
          duration: task.request.duration,
          completedAt: task.completedAt,
        };

        const updatedHistory = addHistoryItem(historyItem);
        this.callbacks.onHistoryUpdate(updatedHistory);
      } else {
        task.status = 'failed';
        task.speed = undefined;
        task.eta = undefined;
        const meaningfulError =
          recentErrors.find((e) => e.startsWith('ERROR:')) ||
          recentErrors[recentErrors.length - 1] ||
          `Download failed with exit code ${code ?? 'unknown'}`;
        task.error = meaningfulError;
      }

      this.emitTaskUpdate(task, true);
      this.emitQueueSync();
      this.processQueue();
    });
  }

  private emitTaskUpdate(task: DownloadTask, force: boolean): void {
    const now = Date.now();
    const last = this.lastEmitTime.get(task.id) ?? 0;
    if (!force && now - last < PROGRESS_THROTTLE_MS) {
      return;
    }
    this.lastEmitTime.set(task.id, now);
    this.callbacks.onDownloadUpdate(cloneTask(task));
  }

  private emitQueueSync(): void {
    this.callbacks.onQueueSync(this.getQueue());
  }
}
