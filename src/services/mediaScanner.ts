import type { MediaItem, MediaKind } from '../core/types/media';
import { saveFileBlob } from './storage';

const VIDEO_EXT = /\.(mp4|webm|mkv|mov|avi|m4v|ogv)$/i;
const AUDIO_EXT = /\.(mp3|flac|wav|m4a|ogg|aac|opus|alac)$/i;

export function detectMediaKind(file: File): MediaKind | null {
  if (file.type.startsWith('video/') || VIDEO_EXT.test(file.name)) return 'video';
  if (file.type.startsWith('audio/') || AUDIO_EXT.test(file.name)) return 'audio';
  return null;
}

export function stripExtension(name: string): string {
  return name.replace(/\.[^/.]+$/, '').replace(/[._]+/g, ' ').trim() || name;
}

async function probeVideoFile(
  url: string
): Promise<{ duration: number; width?: number; height?: number; thumbnailUrl?: string }> {
  return new Promise((resolve) => {
    const video = document.createElement('video');
    video.preload = 'metadata';
    video.muted = true;
    video.playsInline = true;
    video.crossOrigin = 'anonymous';

    const timeout = window.setTimeout(() => {
      cleanup();
      resolve({ duration: 0 });
    }, 6000);

    const cleanup = () => {
      window.clearTimeout(timeout);
      video.removeAttribute('src');
      video.load();
    };

    video.onloadedmetadata = () => {
      const duration = Number.isFinite(video.duration) ? video.duration : 0;
      const width = video.videoWidth || undefined;
      const height = video.videoHeight || undefined;
      if (duration > 0) {
        video.currentTime = Math.min(2, duration * 0.15);
      } else {
        cleanup();
        resolve({ duration, width, height });
      }
    };

    video.onseeked = () => {
      let thumbnailUrl: string | undefined;
      try {
        const canvas = document.createElement('canvas');
        const targetW = 480;
        const aspect = video.videoHeight > 0 ? video.videoWidth / video.videoHeight : 16 / 9;
        canvas.width = targetW;
        canvas.height = Math.round(targetW / aspect);
        const ctx = canvas.getContext('2d');
        if (ctx) {
          ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
          thumbnailUrl = canvas.toDataURL('image/jpeg', 0.8);
        }
      } catch {
        thumbnailUrl = undefined;
      }
      const result = {
        duration: Number.isFinite(video.duration) ? video.duration : 0,
        width: video.videoWidth || undefined,
        height: video.videoHeight || undefined,
        thumbnailUrl,
      };
      cleanup();
      resolve(result);
    };

    video.onerror = () => {
      cleanup();
      resolve({ duration: 0 });
    };

    video.src = url;
  });
}

async function probeAudioFile(url: string): Promise<{ duration: number }> {
  return new Promise((resolve) => {
    const audio = document.createElement('audio');
    audio.preload = 'metadata';
    const timeout = window.setTimeout(() => {
      audio.removeAttribute('src');
      resolve({ duration: 0 });
    }, 4000);

    audio.onloadedmetadata = () => {
      window.clearTimeout(timeout);
      const duration = Number.isFinite(audio.duration) ? audio.duration : 0;
      audio.removeAttribute('src');
      resolve({ duration });
    };
    audio.onerror = () => {
      window.clearTimeout(timeout);
      audio.removeAttribute('src');
      resolve({ duration: 0 });
    };
    audio.src = url;
  });
}

export async function ingestLocalFiles(
  fileList: FileList | File[],
  folderFallback = 'Local files'
): Promise<MediaItem[]> {
  const files = Array.from(fileList);
  const created: MediaItem[] = [];

  for (const file of files) {
    const kind = detectMediaKind(file);
    if (!kind) continue;

    const id = `loc-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    const objectUrl = URL.createObjectURL(file);
    const relativePath = (file as File & { webkitRelativePath?: string }).webkitRelativePath || '';
    const folder = relativePath
      ? relativePath.split('/').slice(0, -1).join('/') || folderFallback
      : folderFallback;

    const meta: {
      duration: number;
      width?: number;
      height?: number;
      thumbnailUrl?: string;
    } =
      kind === 'video' ? await probeVideoFile(objectUrl) : await probeAudioFile(objectUrl);

    // Save smaller blobs (< 180MB) to IndexedDB for reload persistence
    const persistable = file.size <= 180 * 1024 * 1024;
    if (persistable) {
      await saveFileBlob(id, file);
    }

    const ext = file.name.split('.').pop()?.toUpperCase() || kind.toUpperCase();

    created.push({
      id,
      kind,
      title: stripExtension(file.name),
      fileName: file.name,
      folder,
      path: `/${folder}/${file.name}`,
      sourceType: 'local',
      src: objectUrl,
      hasFileBlob: persistable,
      thumbnailUrl: meta.thumbnailUrl,
      duration: meta.duration,
      sizeBytes: file.size,
      addedAt: Date.now(),
      hidden: file.name.startsWith('.'),
      width: meta.width,
      height: meta.height,
      codec: ext,
      artist: kind === 'audio' ? 'Local artist' : undefined,
      album: kind === 'audio' ? folder.split('/').pop() || 'Local album' : undefined,
      audioTracks:
        kind === 'video'
          ? [{ id: 'at-default', label: 'Default track', language: 'und', codec: 'Auto', channels: 'Stereo' }]
          : undefined,
    });
  }

  return created;
}

export async function pickFolderWithPermission(): Promise<
  | { status: 'ok'; folderName: string; files: File[] }
  | { status: 'denied' }
  | { status: 'cancelled' }
  | { status: 'unsupported' }
> {
  const win = window as Window & {
    showDirectoryPicker?: (opts?: { mode?: string }) => Promise<FileSystemDirectoryHandle>;
  };

  if (typeof win.showDirectoryPicker !== 'function') {
    return { status: 'unsupported' };
  }

  try {
    const dirHandle = await win.showDirectoryPicker({ mode: 'read' });
    const collected: File[] = [];

    async function walk(handle: FileSystemDirectoryHandle) {
      // Iterate directory entries via values()
      const iter = (handle as unknown as { values: () => AsyncIterable<FileSystemHandle> }).values();
      for await (const entry of iter) {
        if (entry.kind === 'file') {
          const fileHandle = entry as FileSystemFileHandle;
          const file = await fileHandle.getFile();
          if (detectMediaKind(file)) {
            collected.push(file);
          }
        } else if (entry.kind === 'directory' && !entry.name.startsWith('.')) {
          await walk(entry as FileSystemDirectoryHandle);
        }
      }
    }

    await walk(dirHandle);
    return { status: 'ok', folderName: dirHandle.name, files: collected };
  } catch (err) {
    const name = err instanceof Error ? err.name : '';
    if (name === 'NotAllowedError' || name === 'SecurityError') {
      return { status: 'denied' };
    }
    return { status: 'cancelled' };
  }
}

export function createNetworkMediaItem(rawUrl: string, customTitle?: string): MediaItem | null {
  const trimmed = rawUrl.trim();
  if (!trimmed) return null;
  let parsed: URL;
  try {
    parsed = new URL(trimmed);
  } catch {
    return null;
  }
  if (!['http:', 'https:'].includes(parsed.protocol)) return null;

  const fileName = decodeURIComponent(parsed.pathname.split('/').pop() || 'stream');
  const isAudio = AUDIO_EXT.test(fileName);
  const title = customTitle?.trim() || stripExtension(fileName) || parsed.hostname;

  return {
    id: `url-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
    kind: isAudio ? 'audio' : 'video',
    title,
    fileName,
    folder: 'Network streams',
    path: trimmed,
    sourceType: 'url',
    src: trimmed,
    duration: 0,
    sizeBytes: 0,
    addedAt: Date.now(),
    codec: isAudio ? 'Stream' : 'Network stream',
    artist: isAudio ? parsed.hostname : undefined,
    album: isAudio ? 'Network stream' : undefined,
  };
}
