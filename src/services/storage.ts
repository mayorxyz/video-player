import type {
  AppSettings,
  DownloadJob,
  MediaItem,
  PlaybackHistoryEntry,
  Playlist,
  SavedStream,
} from '../core/types/media';
import {
  DEFAULT_SETTINGS,
  INITIAL_HISTORY,
  INITIAL_MEDIA_ITEMS,
  INITIAL_PLAYLISTS,
} from './sampleLibrary';

const KEYS = {
  items: 'kinetik.library.items.v1',
  history: 'kinetik.library.history.v1',
  playlists: 'kinetik.library.playlists.v1',
  settings: 'kinetik.settings.v1',
  recentFiles: 'kinetik.browse.recent.v1',
  savedStreams: 'kinetik.streams.saved.v1',
  downloadJobs: 'kinetik.downloads.jobs.v1',
};

const DB_NAME = 'kinetik_media_blobs';
const STORE_NAME = 'files';

function openBlobDb(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open(DB_NAME, 1);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_NAME)) {
        db.createObjectStore(STORE_NAME);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
}

export async function saveFileBlob(id: string, blob: Blob): Promise<void> {
  try {
    const db = await openBlobDb();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      tx.objectStore(STORE_NAME).put(blob, id);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
  } catch {
    // Gracefully skip persistence if quota exceeded or private mode blocks IDB
  }
}

export async function loadFileBlob(id: string): Promise<Blob | null> {
  try {
    const db = await openBlobDb();
    return await new Promise<Blob | null>((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readonly');
      const req = tx.objectStore(STORE_NAME).get(id);
      req.onsuccess = () => resolve((req.result as Blob) || null);
      req.onerror = () => reject(req.error);
    });
  } catch {
    return null;
  }
}

export async function deleteFileBlob(id: string): Promise<void> {
  try {
    const db = await openBlobDb();
    await new Promise<void>((resolve) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      tx.objectStore(STORE_NAME).delete(id);
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    });
  } catch {
    // Ignore
  }
}

export async function clearAllBlobs(): Promise<void> {
  try {
    const db = await openBlobDb();
    await new Promise<void>((resolve) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      tx.objectStore(STORE_NAME).clear();
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    });
  } catch {
    // Ignore
  }
}

function readJson<T>(key: string, fallback: T): T {
  try {
    const raw = localStorage.getItem(key);
    if (!raw) return fallback;
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

function writeJson<T>(key: string, value: T): void {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // Ignore storage quota errors
  }
}

export function loadLibraryItems(): MediaItem[] {
  return readJson<MediaItem[]>(KEYS.items, INITIAL_MEDIA_ITEMS);
}

export function saveLibraryItems(items: MediaItem[]): void {
  // Never persist ephemeral blob: URLs; restore them from IndexedDB on boot
  const serializable = items.map((item) =>
    item.sourceType === 'local' ? { ...item, src: undefined } : item
  );
  writeJson(KEYS.items, serializable);
}

export function loadHistory(): Record<string, PlaybackHistoryEntry> {
  return readJson<Record<string, PlaybackHistoryEntry>>(KEYS.history, INITIAL_HISTORY);
}

export function saveHistory(history: Record<string, PlaybackHistoryEntry>): void {
  writeJson(KEYS.history, history);
}

export function loadPlaylists(): Playlist[] {
  return readJson<Playlist[]>(KEYS.playlists, INITIAL_PLAYLISTS);
}

export function savePlaylists(playlists: Playlist[]): void {
  writeJson(KEYS.playlists, playlists);
}

export function loadSettings(): AppSettings {
  return { ...DEFAULT_SETTINGS, ...readJson<Partial<AppSettings>>(KEYS.settings, {}) };
}

export function saveSettings(settings: AppSettings): void {
  writeJson(KEYS.settings, settings);
}

export function loadRecentOpenedIds(): string[] {
  return readJson<string[]>(KEYS.recentFiles, ['vid-tokyo-rain', 'aud-obsidian-pulse', 'vid-coast-highway']);
}

export function saveRecentOpenedIds(ids: string[]): void {
  writeJson(KEYS.recentFiles, ids.slice(0, 12));
}

export function estimateCacheBytes(items: MediaItem[]): number {
  const thumbEstimate = items.filter((i) => i.thumbnailUrl?.startsWith('data:')).length * 42_000;
  const metaEstimate = JSON.stringify(items).length;
  return thumbEstimate + metaEstimate;
}

export function loadSavedStreams(): SavedStream[] {
  return readJson<SavedStream[]>(KEYS.savedStreams, []);
}

export function saveSavedStreams(streams: SavedStream[]): void {
  writeJson(KEYS.savedStreams, streams);
}

export function loadDownloadJobs(): DownloadJob[] {
  // Any job interrupted by page reload should not stay stuck on "downloading"
  const raw = readJson<DownloadJob[]>(KEYS.downloadJobs, []);
  return raw.map((job) =>
    job.status === 'downloading'
      ? { ...job, status: 'cancelled', speedBps: 0, error: 'Interrupted when app closed' }
      : job
  );
}

export function saveDownloadJobs(jobs: DownloadJob[]): void {
  writeJson(KEYS.downloadJobs, jobs);
}

