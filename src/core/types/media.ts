export type NavTab = 'video' | 'audio' | 'downloads' | 'browse' | 'settings';

export type MediaKind = 'video' | 'audio';

export type AspectRatioMode = 'fit' | 'fill' | '16:9' | '4:3' | '21:9';

export type LoopMode = 'off' | 'all' | 'one';

export type SortOption = 'date' | 'title' | 'duration' | 'size';

export type ViewMode = 'grid' | 'list';

export type VideoSubTab = 'all' | 'folders';

export type AudioSubTab = 'songs' | 'folders' | 'artists' | 'albums' | 'playlists';

export interface SubtitleCue {
  id: number;
  start: number; // seconds
  end: number;   // seconds
  text: string;
}

export interface SubtitleTrack {
  id: string;
  label: string;
  language: string;
  cues: SubtitleCue[];
  external?: boolean;
}

export interface AudioTrackMeta {
  id: string;
  label: string;
  language: string;
  codec: string;
  channels: string;
}

export interface MediaItem {
  id: string;
  kind: MediaKind;
  title: string;
  fileName: string;
  folder: string;
  path: string;
  sourceType: 'demo' | 'local' | 'url';
  src?: string;           // object URL or remote URL
  hasFileBlob?: boolean;  // persisted in IndexedDB
  thumbnailUrl?: string;
  duration: number;       // seconds
  sizeBytes: number;
  addedAt: number;        // epoch ms
  hidden?: boolean;
  // Video metadata
  width?: number;
  height?: number;
  codec?: string;
  fps?: number;
  bitrateKbps?: number;
  // Audio metadata
  artist?: string;
  album?: string;
  year?: number;
  sampleRateHz?: number;
  // Tracks
  subtitles?: SubtitleTrack[];
  audioTracks?: AudioTrackMeta[];
  // Demo synth profile for live canvas + Web Audio playback
  demoScene?: 'tokyo' | 'alpine' | 'coast' | 'synth' | 'concrete' | 'vinyl';
}

export interface PlaybackHistoryEntry {
  mediaId: string;
  position: number;
  duration: number;
  lastPlayedAt: number;
  completed: boolean;
}

export interface Playlist {
  id: string;
  name: string;
  description: string;
  mediaIds: string[];
  createdAt: number;
  updatedAt: number;
}

export interface BrowseEntry {
  id: string;
  name: string;
  path: string;
  isDirectory: boolean;
  sizeBytes?: number;
  modifiedAt: number;
  hidden?: boolean;
  kind?: MediaKind;
  mediaId?: string;
  children?: BrowseEntry[];
}

export interface EqualiserPreset {
  id: string;
  name: string;
  bands: [number, number, number, number, number]; // dB for 60, 230, 910, 3600, 14000 Hz
}

export interface AppSettings {
  // Playback
  defaultSpeed: number;
  autoResume: boolean;
  skipSeconds: number;
  autoPlayNext: boolean;
  hardwareAcceleration: boolean;
  // Subtitles
  subtitleEnabled: boolean;
  subtitleSize: 'small' | 'medium' | 'large';
  subtitleDelaySec: number;
  subtitleBackgroundOpacity: number; // 0 to 1
  subtitleColor: '#E2E2E3' | '#F95D1E' | '#FFE082';
  // Audio & EQ
  eqEnabled: boolean;
  eqPresetId: string;
  eqBands: [number, number, number, number, number];
  volumeNormalization: boolean;
  // Library
  scanFolders: string[];
  showHiddenFiles: boolean;
  autoScanOnStart: boolean;
  // Gestures & Shortcuts
  touchGesturesEnabled: boolean;
  doubleTapSkipSec: number;
  mouseWheelVolumeStep: number;
  // Appearance
  compactListRows: boolean;
  showThumbnailsInList: boolean;
  accentColor: string;
  // Permissions (simulated explicit state for web + File System Access tracking)
  storagePermissionState: 'prompt' | 'granted' | 'denied';
  mediaNotificationsEnabled: boolean;
}

export interface MediaPermissionStatus {
  storage: 'prompt' | 'granted' | 'denied';
  notifications: 'prompt' | 'granted' | 'denied';
}

export type StreamCategory = 'live' | 'vod' | 'audio';

export interface SavedStream {
  id: string;
  title: string;
  url: string;
  category: StreamCategory;
  isLive: boolean;
  addedAt: number;
  lastPlayedAt?: number;
}

export type DownloadStatus = 'downloading' | 'completed' | 'failed' | 'cancelled' | 'cors-blocked';

export type DownloadSaveMode = 'both' | 'library' | 'disk';

export interface DownloadJob {
  id: string;
  url: string;
  fileName: string;
  title: string;
  status: DownloadStatus;
  saveMode: DownloadSaveMode;
  progress: number; // 0 to 100
  receivedBytes: number;
  totalBytes: number;
  speedBps: number;
  startedAt: number;
  completedAt?: number;
  mediaId?: string;
  error?: string;
  mimeType?: string;
}

