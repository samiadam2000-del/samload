# SamLoad

A modern Windows desktop video and audio downloader powered by `yt-dlp` and `FFmpeg`, built with Electron, React, TypeScript, Tailwind CSS v4, and Framer Motion.

## Features

- **1000+ Supported Sites**: Powered by `yt-dlp` and `FFmpeg`.
- **Smart URL Analysis**: Fetches video thumbnails, title, channel, duration, available qualities, formats, and approximate sizes.
- **Video & Audio Modes**: Download in `MP4`, `MKV`, `WEBM` (up to 4K/2K/1080p) or extract audio in `MP3`, `M4A`, `WAV` with embedded cover art and metadata.
- **Playlists & Batch Downloads**: Selective playlist downloads and multi-URL batch queueing.
- **Clip / Trim & Subtitles**: Download specific time ranges and fetch or embed `SRT`/`VTT` subtitles.
- **Queue Manager & History**: Concurrent download limits, speed cap, pause/resume, cancel, retry, searchable history, and quick file/folder actions.
- **Smart Clipboard Monitor**: Automatically detects copied video URLs and prompts for quick download.
- **Browser Cookies Support**: Optional cookie import from Chrome, Edge, or Firefox for authenticated content.
- **Apple Liquid Glass UI**: Neutral Obsidian Dark Mode and Frosted Pearl Light Mode, Arabic (`RTL`) primary interface with English (`LTR`) toggle, Rubik typography, and spring morphing transitions.

## Prerequisites

- [Node.js](https://nodejs.org/) (v20+)
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) available on `PATH`
- [FFmpeg](https://ffmpeg.org/) available on `PATH`

## Development

```bash
npm install
npm run dev
```

## Build & Package (Windows)

```bash
npm run typecheck
npm run build
npm run pack
```

The packaged Windows executable is output to `release/win-unpacked/SamLoad.exe`.
