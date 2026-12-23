import type {
  AppSettings,
  BrowseEntry,
  EqualiserPreset,
  MediaItem,
  PlaybackHistoryEntry,
  Playlist,
} from '../core/types/media';

const now = Date.now();
const hour = 3600 * 1000;
const day = 24 * hour;

export const EQUALISER_PRESETS: EqualiserPreset[] = [
  { id: 'flat', name: 'Flat', bands: [0, 0, 0, 0, 0] },
  { id: 'bass', name: 'Bass boost', bands: [5.5, 3.5, 0, 0.5, 1.5] },
  { id: 'vocal', name: 'Vocal clarity', bands: [-2, 0.5, 4, 3, -1] },
  { id: 'cinema', name: 'Cinema', bands: [4.5, 1.5, -1, 2.5, 4] },
  { id: 'late-night', name: 'Late night', bands: [-3, -1, 2.5, 1, -2.5] },
  { id: 'acoustic', name: 'Acoustic', bands: [2, 1.5, 0.5, 2.5, 3] },
];

export const DEFAULT_SETTINGS: AppSettings = {
  defaultSpeed: 1,
  autoResume: true,
  skipSeconds: 10,
  autoPlayNext: true,
  hardwareAcceleration: true,
  subtitleEnabled: true,
  subtitleSize: 'medium',
  subtitleDelaySec: 0,
  subtitleBackgroundOpacity: 0.72,
  subtitleColor: '#E2E2E3',
  eqEnabled: false,
  eqPresetId: 'flat',
  eqBands: [0, 0, 0, 0, 0],
  volumeNormalization: false,
  scanFolders: ['Movies/Cinema', 'Movies/Field Notes', 'Music/Analog Sessions', 'Music/Archive'],
  showHiddenFiles: false,
  autoScanOnStart: true,
  touchGesturesEnabled: true,
  doubleTapSkipSec: 10,
  mouseWheelVolumeStep: 5,
  compactListRows: false,
  showThumbnailsInList: true,
  accentColor: '#F95D1E',
  storagePermissionState: 'granted',
  mediaNotificationsEnabled: true,
};

export const INITIAL_MEDIA_ITEMS: MediaItem[] = [
  {
    id: 'vid-tokyo-rain',
    kind: 'video',
    title: 'After rain in Shinjuku',
    fileName: 'after_rain_shinjuku_4k.mkv',
    folder: 'Movies/Cinema',
    path: '/Movies/Cinema/after_rain_shinjuku_4k.mkv',
    sourceType: 'demo',
    thumbnailUrl: '/src/assets/images/vid_tokyo_rain_1797985838903.jpg',
    duration: 214,
    sizeBytes: 1_480_000_000,
    addedAt: now - 2 * hour,
    width: 3840,
    height: 2160,
    codec: 'HEVC Main 10',
    fps: 24,
    bitrateKbps: 55300,
    demoScene: 'tokyo',
    audioTracks: [
      { id: 'at-1', label: 'Original ambient mix', language: 'en', codec: 'FLAC', channels: '5.1' },
      { id: 'at-2', label: 'Director commentary', language: 'en', codec: 'AAC', channels: '2.0' },
    ],
    subtitles: [
      {
        id: 'sub-en',
        label: 'English',
        language: 'en',
        cues: [
          { id: 1, start: 1, end: 5.5, text: 'Midnight rain turns every alley into a dark mirror.' },
          { id: 2, start: 6.5, end: 11, text: 'The last trains fade out beneath the concrete expressway.' },
          { id: 3, start: 12.5, end: 18, text: 'Only paper lanterns and wet asphalt keep watch until dawn.' },
          { id: 4, start: 20, end: 26, text: 'Shot on 35mm anamorphic glass, natural street illumination only.' },
        ],
      },
      {
        id: 'sub-cc',
        label: 'English (Captions)',
        language: 'en-CC',
        cues: [
          { id: 1, start: 1, end: 5.5, text: '[steady rainfall on corrugated metal]' },
          { id: 2, start: 6.5, end: 11, text: '[distant commuter chime echoing]' },
          { id: 3, start: 12.5, end: 18, text: '[footsteps pacing softly through puddles]' },
        ],
      },
    ],
  },
  {
    id: 'vid-alpine-ridge',
    kind: 'video',
    title: 'First light on Bernina ridge',
    fileName: 'bernina_ridge_bluehour.mp4',
    folder: 'Movies/Field Notes',
    path: '/Movies/Field Notes/bernina_ridge_bluehour.mp4',
    sourceType: 'demo',
    thumbnailUrl: '/src/assets/images/vid_alpine_ridge_1797985838543.jpg',
    duration: 168,
    sizeBytes: 842_000_000,
    addedAt: now - 14 * hour,
    width: 3840,
    height: 2160,
    codec: 'H.265',
    fps: 30,
    bitrateKbps: 40100,
    demoScene: 'alpine',
    audioTracks: [
      { id: 'at-1', label: 'Field stereo capture', language: 'en', codec: 'PCM', channels: '2.0' },
    ],
    subtitles: [
      {
        id: 'sub-en',
        label: 'English',
        language: 'en',
        cues: [
          { id: 1, start: 1.5, end: 6, text: 'At 3,800 meters the mist stays trapped inside the valley.' },
          { id: 2, start: 7.5, end: 12.5, text: 'One razor edge of copper light reaches the granite crest.' },
          { id: 3, start: 14, end: 19.5, text: 'Wind speed holds steady at twelve knots across the north face.' },
        ],
      },
    ],
  },
  {
    id: 'vid-coast-highway',
    kind: 'video',
    title: 'Highway One at dusk',
    fileName: 'highway_one_dusk_1080p.mp4',
    folder: 'Movies/Field Notes',
    path: '/Movies/Field Notes/highway_one_dusk_1080p.mp4',
    sourceType: 'demo',
    thumbnailUrl: '/src/assets/images/vid_coast_highway_1797985839957.jpg',
    duration: 302,
    sizeBytes: 615_000_000,
    addedAt: now - 2 * day,
    width: 1920,
    height: 1080,
    codec: 'H.264 High',
    fps: 60,
    bitrateKbps: 16290,
    demoScene: 'coast',
    audioTracks: [
      { id: 'at-1', label: 'Stereo master', language: 'en', codec: 'AAC', channels: '2.0' },
    ],
    subtitles: [
      {
        id: 'sub-en',
        label: 'English',
        language: 'en',
        cues: [
          { id: 1, start: 1, end: 5, text: 'Low tide exposes the dark basalt shelf below the guardrail.' },
          { id: 2, start: 6.5, end: 11.5, text: 'Headlights cut ahead through salt spray drifting up the cliff.' },
        ],
      },
    ],
  },
  {
    id: 'aud-obsidian-pulse',
    kind: 'audio',
    title: 'Patch bay study no. 4',
    fileName: 'patch_bay_study_04.flac',
    folder: 'Music/Analog Sessions',
    path: '/Music/Analog Sessions/patch_bay_study_04.flac',
    sourceType: 'demo',
    thumbnailUrl: '/src/assets/images/alb_obsidian_synth_1797985839431.jpg',
    duration: 248,
    sizeBytes: 64_200_000,
    addedAt: now - 4 * hour,
    artist: 'Hana Sato',
    album: 'Voltage Studies',
    year: 2026,
    codec: 'FLAC',
    sampleRateHz: 96000,
    bitrateKbps: 2070,
    demoScene: 'synth',
  },
  {
    id: 'aud-concrete-echo',
    kind: 'audio',
    title: 'Rotunda reverberation',
    fileName: 'rotunda_reverberation.flac',
    folder: 'Music/Archive',
    path: '/Music/Archive/rotunda_reverberation.flac',
    sourceType: 'demo',
    thumbnailUrl: '/src/assets/images/alb_concrete_echo_1797985839575.jpg',
    duration: 312,
    sizeBytes: 58_400_000,
    addedAt: now - 1 * day,
    artist: 'Martin Keller',
    album: 'Monolith Spaces',
    year: 2025,
    codec: 'FLAC',
    sampleRateHz: 48000,
    bitrateKbps: 1495,
    demoScene: 'concrete',
  },
  {
    id: 'aud-night-vinyl',
    kind: 'audio',
    title: 'Warm groove at 33 rpm',
    fileName: 'warm_groove_33rpm.m4a',
    folder: 'Music/Analog Sessions',
    path: '/Music/Analog Sessions/warm_groove_33rpm.m4a',
    sourceType: 'demo',
    thumbnailUrl: '/src/assets/images/alb_night_vinyl_1797985840339.jpg',
    duration: 196,
    sizeBytes: 18_900_000,
    addedAt: now - 3 * day,
    artist: 'Hana Sato',
    album: 'Late Pressing',
    year: 2026,
    codec: 'ALAC',
    sampleRateHz: 44100,
    bitrateKbps: 770,
    demoScene: 'vinyl',
  },
  {
    id: 'aud-hidden-take',
    kind: 'audio',
    title: '.studio_test_tone_1k',
    fileName: '.studio_test_tone_1k.wav',
    folder: 'Music/Archive',
    path: '/Music/Archive/.studio_test_tone_1k.wav',
    sourceType: 'demo',
    thumbnailUrl: '/src/assets/images/alb_concrete_echo_1797985839575.jpg',
    duration: 45,
    sizeBytes: 8_200_000,
    addedAt: now - 5 * day,
    artist: 'Martin Keller',
    album: 'Monolith Spaces',
    year: 2025,
    codec: 'WAV',
    sampleRateHz: 48000,
    bitrateKbps: 1450,
    hidden: true,
    demoScene: 'concrete',
  },
];

export const INITIAL_HISTORY: Record<string, PlaybackHistoryEntry> = {
  'vid-tokyo-rain': {
    mediaId: 'vid-tokyo-rain',
    position: 86,
    duration: 214,
    lastPlayedAt: now - 45 * 60 * 1000,
    completed: false,
  },
  'vid-coast-highway': {
    mediaId: 'vid-coast-highway',
    position: 210,
    duration: 302,
    lastPlayedAt: now - 6 * hour,
    completed: false,
  },
  'aud-obsidian-pulse': {
    mediaId: 'aud-obsidian-pulse',
    position: 92,
    duration: 248,
    lastPlayedAt: now - 90 * 60 * 1000,
    completed: false,
  },
};

export const INITIAL_PLAYLISTS: Playlist[] = [
  {
    id: 'pl-late-night',
    name: 'Late night focus',
    description: 'Low-end analog textures and spatial recordings.',
    mediaIds: ['aud-obsidian-pulse', 'aud-concrete-echo', 'aud-night-vinyl'],
    createdAt: now - 4 * day,
    updatedAt: now - 1 * day,
  },
  {
    id: 'pl-reference',
    name: 'Reference reels',
    description: 'High-bitrate cinema clips for display calibration.',
    mediaIds: ['vid-tokyo-rain', 'vid-alpine-ridge', 'vid-coast-highway'],
    createdAt: now - 6 * day,
    updatedAt: now - 2 * hour,
  },
];

export function buildBrowseTree(items: MediaItem[]): BrowseEntry[] {
  const folderMap = new Map<string, BrowseEntry>();

  const ensureFolder = (folderPath: string): BrowseEntry => {
    const normalized = folderPath.replace(/^\/+/, '');
    if (folderMap.has(normalized)) return folderMap.get(normalized)!;

    const parts = normalized.split('/');
    const name = parts[parts.length - 1];
    const entry: BrowseEntry = {
      id: `dir-${normalized}`,
      name,
      path: `/${normalized}`,
      isDirectory: true,
      modifiedAt: now - hour,
      hidden: name.startsWith('.'),
      children: [],
    };
    folderMap.set(normalized, entry);

    if (parts.length > 1) {
      const parentPath = parts.slice(0, -1).join('/');
      const parent = ensureFolder(parentPath);
      if (!parent.children!.some((c) => c.id === entry.id)) {
        parent.children!.push(entry);
      }
    }
    return entry;
  };

  for (const item of items) {
    const folder = ensureFolder(item.folder);
    folder.children!.push({
      id: `file-${item.id}`,
      name: item.fileName,
      path: item.path,
      isDirectory: false,
      sizeBytes: item.sizeBytes,
      modifiedAt: item.addedAt,
      hidden: item.hidden || item.fileName.startsWith('.'),
      kind: item.kind,
      mediaId: item.id,
    });
  }

  // Also include a dot-cache folder to demonstrate "Show hidden files"
  const cacheFolder: BrowseEntry = {
    id: 'dir-.kinetik_cache',
    name: '.kinetik_cache',
    path: '/.kinetik_cache',
    isDirectory: true,
    modifiedAt: now - 3 * hour,
    hidden: true,
    children: [
      {
        id: 'file-cache-thumbs',
        name: 'thumbnails.db',
        path: '/.kinetik_cache/thumbnails.db',
        isDirectory: false,
        sizeBytes: 14_200_000,
        modifiedAt: now - 3 * hour,
        hidden: true,
      },
    ],
  };

  const roots: BrowseEntry[] = [];
  for (const [key, entry] of folderMap.entries()) {
    if (!key.includes('/')) {
      roots.push(entry);
    }
  }
  roots.push(cacheFolder);
  return roots.sort((a, b) => a.name.localeCompare(b.name));
}
