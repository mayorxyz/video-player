import { useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  CheckCircle2,
  Copy,
  Download,
  ExternalLink,
  FolderDown,
  HardDriveDownload,
  Link2,
  Loader2,
  Play,
  Radio,
  RotateCcw,
  Trash2,
  X,
} from 'lucide-react';
import type {
  DownloadJob,
  DownloadSaveMode,
  MediaItem,
  SavedStream,
  StreamCategory,
} from '../../core/types/media';
import { CustomSelect, type SelectOption } from '../../core/components/CustomSelect';
import { EmptyState } from '../../core/components/StateViews';
import { formatBytes } from '../../core/utils/format';
import { createNetworkMediaItem, stripExtension } from '../../services/mediaScanner';
import { saveFileBlob } from '../../services/storage';

type DownloadsTab = 'download' | 'stream';

interface DownloadsScreenProps {
  libraryItems: MediaItem[];
  savedStreams: SavedStream[];
  downloadJobs: DownloadJob[];
  onSaveStreams: React.Dispatch<React.SetStateAction<SavedStream[]>>;
  onUpdateDownloadJobs: React.Dispatch<React.SetStateAction<DownloadJob[]>>;
  onAddMediaItem: (item: MediaItem) => void;
  onPlayMedia: (item: MediaItem, queue?: MediaItem[]) => void;
  onNotify: (message: string) => void;
}

const STREAM_TYPE_OPTIONS: SelectOption<StreamCategory>[] = [
  { value: 'live', label: 'Live stream', description: 'HLS (.m3u8) or live broadcast URL' },
  { value: 'vod', label: 'Video URL', description: 'Direct MP4, WebM, or MOV video' },
  { value: 'audio', label: 'Audio stream', description: 'MP3, AAC, OGG, or radio stream' },
];

const SAVE_MODE_OPTIONS: SelectOption<DownloadSaveMode>[] = [
  { value: 'both', label: 'Library & device', description: 'Save offline in app and download file' },
  { value: 'library', label: 'Library only', description: 'Store offline inside Kinetik Player' },
  { value: 'disk', label: 'Device file', description: 'Download directly to your browser folder' },
];

function parseValidHttpUrl(raw: string): URL | null {
  const trimmed = raw.trim();
  if (!trimmed) return null;
  try {
    const parsed = new URL(trimmed);
    if (!['http:', 'https:'].includes(parsed.protocol)) return null;
    return parsed;
  } catch {
    return null;
  }
}

function guessFileName(parsed: URL, customTitle?: string): string {
  const rawName = decodeURIComponent(parsed.pathname.split('/').pop() || '');
  const hasExt = /\.[a-zA-Z0-9]{2,5}$/.test(rawName);
  if (customTitle?.trim()) {
    const cleanTitle = customTitle.trim().replace(/[\\/:*?"<>|]+/g, '-');
    if (hasExt) {
      const ext = rawName.split('.').pop();
      return `${cleanTitle}.${ext}`;
    }
    return `${cleanTitle}.mp4`;
  }
  if (rawName && hasExt) return rawName;
  if (rawName) return `${rawName}.mp4`;
  return `media-${Date.now()}.mp4`;
}

function triggerBrowserSave(blob: Blob, fileName: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = fileName;
  a.style.display = 'none';
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 4000);
}

function detectCategory(url: string): StreamCategory {
  if (/\.m3u8(\?.*)?$/i.test(url)) return 'live';
  if (/\.(mp3|aac|ogg|opus|m4a|wav|flac)(\?.*)?$/i.test(url)) return 'audio';
  return 'vod';
}

export function DownloadsScreen({
  libraryItems,
  savedStreams,
  downloadJobs,
  onSaveStreams,
  onUpdateDownloadJobs,
  onAddMediaItem,
  onPlayMedia,
  onNotify,
}: DownloadsScreenProps) {
  const [activeSubTab, setActiveSubTab] = useState<DownloadsTab>('stream');

  // Stream form state
  const [streamUrl, setStreamUrl] = useState('');
  const [streamTitle, setStreamTitle] = useState('');
  const [streamCategory, setStreamCategory] = useState<StreamCategory>('live');
  const [streamError, setStreamError] = useState<string | null>(null);

  // Download form state
  const [downloadUrl, setDownloadUrl] = useState('');
  const [downloadTitle, setDownloadTitle] = useState('');
  const [saveMode, setSaveMode] = useState<DownloadSaveMode>('both');
  const [downloadError, setDownloadError] = useState<string | null>(null);

  const abortControllersRef = useRef<Map<string, AbortController>>(new Map());
  const downloadedBlobsRef = useRef<Map<string, Blob>>(new Map());

  const activeCount = useMemo(
    () => downloadJobs.filter((j) => j.status === 'downloading').length,
    [downloadJobs]
  );

  const completedCount = useMemo(
    () => downloadJobs.filter((j) => j.status === 'completed').length,
    [downloadJobs]
  );

  const handleStreamUrlChange = (val: string) => {
    setStreamUrl(val);
    setStreamError(null);
    const trimmed = val.trim();
    if (trimmed) {
      setStreamCategory(detectCategory(trimmed));
    }
  };

  const launchStreamItem = (url: string, title: string, category: StreamCategory) => {
    const base = createNetworkMediaItem(url, title || undefined);
    if (!base) {
      setStreamError('Enter a valid HTTP or HTTPS stream URL.');
      return;
    }
    const kind = category === 'audio' ? 'audio' : 'video';
    const media: MediaItem = {
      ...base,
      kind,
      codec: category === 'live' || /\.m3u8(\?.*)?$/i.test(url) ? 'HLS Live' : base.codec,
      folder: category === 'live' ? 'Live streams' : 'Network streams',
    };
    onAddMediaItem(media);
    onPlayMedia(media, [media, ...libraryItems.filter((i) => i.kind === kind)]);
  };

  const handleStartStream = (e: React.FormEvent) => {
    e.preventDefault();
    const parsed = parseValidHttpUrl(streamUrl);
    if (!parsed) {
      setStreamError('Enter a valid HTTP or HTTPS URL (for example an .m3u8 or .mp4 link).');
      return;
    }
    const resolvedTitle =
      streamTitle.trim() ||
      stripExtension(decodeURIComponent(parsed.pathname.split('/').pop() || '')) ||
      parsed.hostname;

    const existing = savedStreams.find((s) => s.url === parsed.href);
    if (existing) {
      onSaveStreams((prev) =>
        prev.map((s) =>
          s.id === existing.id
            ? { ...s, title: resolvedTitle, category: streamCategory, lastPlayedAt: Date.now() }
            : s
        )
      );
    } else {
      const entry: SavedStream = {
        id: `str-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
        title: resolvedTitle,
        url: parsed.href,
        category: streamCategory,
        isLive: streamCategory === 'live',
        addedAt: Date.now(),
        lastPlayedAt: Date.now(),
      };
      onSaveStreams((prev) => [entry, ...prev]);
    }

    launchStreamItem(parsed.href, resolvedTitle, streamCategory);
    setStreamUrl('');
    setStreamTitle('');
  };

  const handleSaveStreamOnly = () => {
    const parsed = parseValidHttpUrl(streamUrl);
    if (!parsed) {
      setStreamError('Enter a valid HTTP or HTTPS URL first.');
      return;
    }
    if (savedStreams.some((s) => s.url === parsed.href)) {
      onNotify('Stream is already saved');
      return;
    }
    const resolvedTitle =
      streamTitle.trim() ||
      stripExtension(decodeURIComponent(parsed.pathname.split('/').pop() || '')) ||
      parsed.hostname;

    onSaveStreams((prev) => [
      {
        id: `str-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
        title: resolvedTitle,
        url: parsed.href,
        category: streamCategory,
        isLive: streamCategory === 'live',
        addedAt: Date.now(),
      },
      ...prev,
    ]);
    setStreamUrl('');
    setStreamTitle('');
    onNotify('Stream saved');
  };

  const runDownload = async (job: DownloadJob) => {
    const controller = new AbortController();
    abortControllersRef.current.set(job.id, controller);

    const startMs = performance.now();
    let lastUiUpdate = 0;

    try {
      const response = await fetch(job.url, {
        signal: controller.signal,
        mode: 'cors',
      });

      if (!response.ok) {
        throw new Error(`Server responded with ${response.status} ${response.statusText}`);
      }

      const contentType = response.headers.get('content-type') || '';
      const totalHeader = Number(response.headers.get('content-length') || 0);
      const totalBytes = Number.isFinite(totalHeader) && totalHeader > 0 ? totalHeader : 0;

      let blob: Blob;
      if (response.body) {
        const reader = response.body.getReader();
        const chunks: Uint8Array[] = [];
        let receivedBytes = 0;

        while (true) {
          const { done, value } = await reader.read();
          if (done) break;
          if (value) {
            chunks.push(value);
            receivedBytes += value.byteLength;
            const now = performance.now();
            if (now - lastUiUpdate > 140) {
              const elapsedSec = Math.max(0.1, (now - startMs) / 1000);
              const speedBps = receivedBytes / elapsedSec;
              const progress =
                totalBytes > 0 ? Math.min(99, Math.round((receivedBytes / totalBytes) * 100)) : 0;
              onUpdateDownloadJobs((prev) =>
                prev.map((j) =>
                  j.id === job.id
                    ? { ...j, receivedBytes, totalBytes, speedBps, progress }
                    : j
                )
              );
              lastUiUpdate = now;
            }
          }
        }
        const blobParts: BlobPart[] = chunks.map(
          (chunk) => chunk.slice().buffer as ArrayBuffer
        );
        blob = new Blob(blobParts, {
          type: contentType || 'video/mp4',
        });
      } else {
        blob = await response.blob();
      }

      downloadedBlobsRef.current.set(job.id, blob);

      let mediaId: string | undefined;
      if (job.saveMode === 'library' || job.saveMode === 'both') {
        mediaId = `dl-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`;
        const isAudio =
          contentType.startsWith('audio/') ||
          /\.(mp3|m4a|wav|ogg|opus|flac|aac)$/i.test(job.fileName);
        const persistable = blob.size <= 180 * 1024 * 1024;
        if (persistable) {
          await saveFileBlob(mediaId, blob);
        }
        const objectUrl = URL.createObjectURL(blob);
        const mediaItem: MediaItem = {
          id: mediaId,
          kind: isAudio ? 'audio' : 'video',
          title: job.title,
          fileName: job.fileName,
          folder: 'Downloads',
          path: `/Downloads/${job.fileName}`,
          sourceType: 'local',
          src: objectUrl,
          hasFileBlob: persistable,
          duration: 0,
          sizeBytes: blob.size,
          addedAt: Date.now(),
          codec: job.fileName.split('.').pop()?.toUpperCase() || (isAudio ? 'AUDIO' : 'VIDEO'),
          artist: isAudio ? 'Downloaded' : undefined,
          album: isAudio ? 'Downloads' : undefined,
        };
        onAddMediaItem(mediaItem);
      }

      if (job.saveMode === 'disk' || job.saveMode === 'both') {
        triggerBrowserSave(blob, job.fileName);
      }

      onUpdateDownloadJobs((prev) =>
        prev.map((j) =>
          j.id === job.id
            ? {
                ...j,
                status: 'completed',
                progress: 100,
                receivedBytes: blob.size,
                totalBytes: blob.size,
                speedBps: 0,
                completedAt: Date.now(),
                mediaId: mediaId || j.mediaId,
                mimeType: blob.type,
              }
            : j
        )
      );
      onNotify(`Downloaded "${job.title}"`);
    } catch (err) {
      if (controller.signal.aborted) {
        onUpdateDownloadJobs((prev) =>
          prev.map((j) =>
            j.id === job.id
              ? { ...j, status: 'cancelled', speedBps: 0, error: 'Cancelled by user' }
              : j
          )
        );
        return;
      }

      const message = err instanceof Error ? err.message : 'Download failed';
      const likelyCors =
        err instanceof TypeError || /failed to fetch|networkerror|cors/i.test(message);

      onUpdateDownloadJobs((prev) =>
        prev.map((j) =>
          j.id === job.id
            ? {
                ...j,
                status: likelyCors ? 'cors-blocked' : 'failed',
                speedBps: 0,
                error: likelyCors
                  ? 'This server blocks direct in-app downloads (CORS). Stream directly or open in browser.'
                  : message,
              }
            : j
        )
      );
    } finally {
      abortControllersRef.current.delete(job.id);
    }
  };

  const handleStartDownload = (e: React.FormEvent) => {
    e.preventDefault();
    const parsed = parseValidHttpUrl(downloadUrl);
    if (!parsed) {
      setDownloadError('Enter a valid HTTP or HTTPS direct media URL.');
      return;
    }

    if (/\.m3u8(\?.*)?$/i.test(parsed.href)) {
      setDownloadError('HLS (.m3u8) links are live playlists — open them in the Live Stream tab.');
      return;
    }

    const fileName = guessFileName(parsed, downloadTitle);
    const title = downloadTitle.trim() || stripExtension(fileName);
    const job: DownloadJob = {
      id: `job-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
      url: parsed.href,
      fileName,
      title,
      status: 'downloading',
      saveMode,
      progress: 0,
      receivedBytes: 0,
      totalBytes: 0,
      speedBps: 0,
      startedAt: Date.now(),
    };

    onUpdateDownloadJobs((prev) => [job, ...prev]);
    setDownloadUrl('');
    setDownloadTitle('');
    setDownloadError(null);
    void runDownload(job);
  };

  const handleCancelJob = (id: string) => {
    const controller = abortControllersRef.current.get(id);
    if (controller) {
      controller.abort();
    }
  };

  const handleRetryJob = (job: DownloadJob) => {
    const reset: DownloadJob = {
      ...job,
      status: 'downloading',
      progress: 0,
      receivedBytes: 0,
      speedBps: 0,
      error: undefined,
      startedAt: Date.now(),
    };
    onUpdateDownloadJobs((prev) => prev.map((j) => (j.id === job.id ? reset : j)));
    void runDownload(reset);
  };

  const handleCopyUrl = async (url: string) => {
    try {
      await navigator.clipboard.writeText(url);
      onNotify('Link copied');
    } catch {
      onNotify('Could not copy link');
    }
  };

  const handlePlayCompleted = (job: DownloadJob) => {
    if (job.mediaId) {
      const found = libraryItems.find((i) => i.id === job.mediaId);
      if (found) {
        onPlayMedia(found, [found]);
        return;
      }
    }
    const blob = downloadedBlobsRef.current.get(job.id);
    if (blob) {
      const tempItem: MediaItem = {
        id: job.id,
        kind: (job.mimeType || '').startsWith('audio/') ? 'audio' : 'video',
        title: job.title,
        fileName: job.fileName,
        folder: 'Downloads',
        path: `/Downloads/${job.fileName}`,
        sourceType: 'local',
        src: URL.createObjectURL(blob),
        duration: 0,
        sizeBytes: blob.size,
        addedAt: Date.now(),
      };
      onPlayMedia(tempItem, [tempItem]);
      return;
    }
    launchStreamItem(job.url, job.title, detectCategory(job.url));
  };

  return (
    <div className="animate-kinetik-enter space-y-8 pb-8">
      {/* Header */}
      <header className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="font-display text-[28px] leading-[34px] font-bold tracking-tight text-on-surface md:text-[36px] md:leading-[42px]">
            Stream &amp; Download
          </h1>
          <p className="mt-1 text-sm text-on-surface-variant">
            Play live HLS or network streams and save direct video files for offline playback
          </p>
        </div>

        {/* Mode toggle */}
        <div className="no-scrollbar flex max-w-full items-center gap-1 self-start overflow-x-auto rounded-full bg-surface-low p-1 sm:self-auto">
          <button
            type="button"
            onClick={() => setActiveSubTab('stream')}
            className={`inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-semibold transition-colors cursor-pointer whitespace-nowrap ${
              activeSubTab === 'stream'
                ? 'bg-surface-highest text-on-surface'
                : 'text-on-surface-variant hover:text-on-surface'
            }`}
          >
            <Radio className="h-3.5 w-3.5" />
            <span>Live stream</span>
          </button>
          <button
            type="button"
            onClick={() => setActiveSubTab('download')}
            className={`inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-semibold transition-colors cursor-pointer whitespace-nowrap ${
              activeSubTab === 'download'
                ? 'bg-surface-highest text-on-surface'
                : 'text-on-surface-variant hover:text-on-surface'
            }`}
          >
            <Download className="h-3.5 w-3.5" />
            <span>Downloads</span>
            {activeCount > 0 && (
              <span className="ml-0.5 rounded-full bg-accent px-1.5 py-0.2 font-mono text-[10px] font-bold text-accent-on-container tabular-nums">
                {activeCount}
              </span>
            )}
          </button>
        </div>
      </header>

      {activeSubTab === 'stream' ? (
        <div className="space-y-6">
          {/* Live stream composer */}
          <form
            onSubmit={handleStartStream}
            className="rounded-3xl bg-surface-low p-5 sm:p-6 space-y-4"
          >
            <div className="flex items-center gap-2.5">
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-accent/15 text-accent">
                <Radio className="h-4.5 w-4.5" strokeWidth={2} />
              </div>
              <div className="min-w-0">
                <h2 className="font-display text-base font-bold text-on-surface">
                  Open live stream or video URL
                </h2>
                <p className="text-xs text-on-surface-variant">
                  Supports HLS (.m3u8) live broadcasts, MP4/WebM videos, and audio streams
                </p>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-3 md:grid-cols-12">
              <div className="relative min-w-0 md:col-span-6">
                <Link2 className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-outline" />
                <input
                  type="url"
                  value={streamUrl}
                  onChange={(e) => handleStreamUrlChange(e.target.value)}
                  placeholder="https://example.com/live/stream.m3u8"
                  className="h-10 w-full rounded-full bg-surface-container pl-10 pr-4 text-sm text-on-surface placeholder:text-outline outline-none focus:ring-1 focus:ring-accent"
                />
              </div>

              <div className="min-w-0 md:col-span-3">
                <input
                  type="text"
                  value={streamTitle}
                  onChange={(e) => setStreamTitle(e.target.value)}
                  placeholder="Title (optional)"
                  className="h-10 w-full rounded-full bg-surface-container px-4 text-sm text-on-surface placeholder:text-outline outline-none focus:ring-1 focus:ring-accent"
                />
              </div>

              <div className="min-w-0 md:col-span-3">
                <CustomSelect<StreamCategory>
                  ariaLabel="Stream type"
                  value={streamCategory}
                  options={STREAM_TYPE_OPTIONS}
                  onChange={setStreamCategory}
                  size="md"
                  align="right"
                  className="w-full"
                  menuClassName="min-w-[230px]"
                />
              </div>
            </div>

            {streamError && (
              <p className="flex items-center gap-1.5 text-xs font-medium text-error">
                <AlertCircle className="h-3.5 w-3.5 shrink-0" />
                {streamError}
              </p>
            )}

            <div className="flex flex-wrap items-center gap-2.5 pt-1">
              <button
                type="submit"
                className="inline-flex h-10 items-center gap-2 rounded-full bg-accent px-5 text-sm font-semibold text-accent-on-container transition-colors hover:bg-accent-hover cursor-pointer"
              >
                <Play className="h-4 w-4 fill-current" />
                <span>Stream now</span>
              </button>
              <button
                type="button"
                onClick={handleSaveStreamOnly}
                className="inline-flex h-10 items-center gap-2 rounded-full bg-surface-high px-4 text-sm font-semibold text-on-surface transition-colors hover:bg-surface-highest cursor-pointer"
              >
                <span>Save to list</span>
              </button>
            </div>
          </form>

          {/* Saved streams */}
          <section className="space-y-3">
            <div className="flex items-center justify-between">
              <h2 className="font-display text-lg font-bold text-on-surface">
                Saved streams
              </h2>
              {savedStreams.length > 0 && (
                <span className="font-mono text-xs text-outline tabular-nums">
                  {savedStreams.length} saved
                </span>
              )}
            </div>

            {savedStreams.length === 0 ? (
              <EmptyState
                title="No saved streams yet"
                description="Paste any HTTP or HTTPS live HLS (.m3u8), MP4, or radio URL above to watch live or bookmark it for later."
              />
            ) : (
              <div className="divide-y divide-outline-variant/20 overflow-hidden rounded-2xl bg-surface-low">
                {savedStreams.map((stream) => (
                  <div
                    key={stream.id}
                    className="flex flex-col gap-3 px-4 py-3.5 transition-colors hover:bg-surface-container sm:flex-row sm:items-center sm:justify-between"
                  >
                    <div className="flex min-w-0 items-center gap-3">
                      <div
                        className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-xl ${
                          stream.isLive
                            ? 'bg-accent/15 text-accent'
                            : 'bg-surface-high text-on-surface-variant'
                        }`}
                      >
                        <Radio className="h-4 w-4" />
                      </div>
                      <div className="min-w-0">
                        <div className="flex items-center gap-2">
                          <p className="truncate text-sm font-semibold text-on-surface">
                            {stream.title}
                          </p>
                          {stream.isLive && (
                            <span className="inline-flex shrink-0 items-center gap-1 rounded-full bg-accent/15 px-2 py-0.5 font-mono text-[10px] font-bold uppercase tracking-wide text-accent">
                              <span className="h-1.5 w-1.5 rounded-full bg-accent animate-pulse" />
                              Live
                            </span>
                          )}
                        </div>
                        <p className="mt-0.5 truncate font-mono text-xs text-outline">
                          {stream.url}
                        </p>
                      </div>
                    </div>

                    <div className="flex shrink-0 flex-wrap items-center gap-1.5 self-end sm:self-auto">
                      <button
                        type="button"
                        onClick={() => {
                          onSaveStreams((prev) =>
                            prev.map((s) =>
                              s.id === stream.id ? { ...s, lastPlayedAt: Date.now() } : s
                            )
                          );
                          launchStreamItem(stream.url, stream.title, stream.category);
                        }}
                        className="inline-flex h-8 items-center gap-1.5 rounded-full bg-accent px-3.5 text-xs font-semibold text-accent-on-container transition-colors hover:bg-accent-hover cursor-pointer"
                      >
                        <Play className="h-3 w-3 fill-current" />
                        <span>Play</span>
                      </button>
                      <button
                        type="button"
                        aria-label="Copy stream URL"
                        onClick={() => void handleCopyUrl(stream.url)}
                        className="flex h-8 w-8 items-center justify-center rounded-full bg-surface-high text-on-surface-variant transition-colors hover:bg-surface-highest hover:text-on-surface cursor-pointer"
                      >
                        <Copy className="h-3.5 w-3.5" />
                      </button>
                      <button
                        type="button"
                        aria-label="Remove stream"
                        onClick={() => {
                          onSaveStreams((prev) => prev.filter((s) => s.id !== stream.id));
                          onNotify('Stream removed');
                        }}
                        className="flex h-8 w-8 items-center justify-center rounded-full bg-surface-high text-on-surface-variant transition-colors hover:bg-error/20 hover:text-error cursor-pointer"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </section>
        </div>
      ) : (
        <div className="space-y-6">
          {/* Download composer */}
          <form
            onSubmit={handleStartDownload}
            className="rounded-3xl bg-surface-low p-5 sm:p-6 space-y-4"
          >
            <div className="flex items-center gap-2.5">
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-accent/15 text-accent">
                <FolderDown className="h-4.5 w-4.5" strokeWidth={2} />
              </div>
              <div className="min-w-0">
                <h2 className="font-display text-base font-bold text-on-surface">
                  Download video or audio file
                </h2>
                <p className="text-xs text-on-surface-variant">
                  Paste a direct HTTP/HTTPS file link (MP4, WebM, MOV, MP3) to save offline
                </p>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-3 md:grid-cols-12">
              <div className="relative min-w-0 md:col-span-6">
                <Link2 className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-outline" />
                <input
                  type="url"
                  value={downloadUrl}
                  onChange={(e) => {
                    setDownloadUrl(e.target.value);
                    setDownloadError(null);
                  }}
                  placeholder="https://example.com/videos/clip.mp4"
                  className="h-10 w-full rounded-full bg-surface-container pl-10 pr-4 text-sm text-on-surface placeholder:text-outline outline-none focus:ring-1 focus:ring-accent"
                />
              </div>

              <div className="min-w-0 md:col-span-3">
                <input
                  type="text"
                  value={downloadTitle}
                  onChange={(e) => setDownloadTitle(e.target.value)}
                  placeholder="File title (optional)"
                  className="h-10 w-full rounded-full bg-surface-container px-4 text-sm text-on-surface placeholder:text-outline outline-none focus:ring-1 focus:ring-accent"
                />
              </div>

              <div className="min-w-0 md:col-span-3">
                <CustomSelect<DownloadSaveMode>
                  ariaLabel="Download save location"
                  value={saveMode}
                  options={SAVE_MODE_OPTIONS}
                  onChange={setSaveMode}
                  size="md"
                  align="right"
                  className="w-full"
                  menuClassName="min-w-[240px]"
                />
              </div>
            </div>

            {downloadError && (
              <p className="flex items-center gap-1.5 text-xs font-medium text-error">
                <AlertCircle className="h-3.5 w-3.5 shrink-0" />
                {downloadError}
              </p>
            )}

            <div className="flex flex-wrap items-center gap-2.5 pt-1">
              <button
                type="submit"
                className="inline-flex h-10 items-center gap-2 rounded-full bg-accent px-5 text-sm font-semibold text-accent-on-container transition-colors hover:bg-accent-hover cursor-pointer"
              >
                <Download className="h-4 w-4" />
                <span>Start download</span>
              </button>
            </div>
          </form>

          {/* Queue & completed downloads */}
          <section className="space-y-3">
            <div className="flex items-center justify-between">
              <h2 className="font-display text-lg font-bold text-on-surface">
                Queue &amp; history
              </h2>
              {completedCount > 0 && (
                <button
                  type="button"
                  onClick={() =>
                    onUpdateDownloadJobs((prev) =>
                      prev.filter((j) => j.status !== 'completed')
                    )
                  }
                  className="text-xs font-semibold text-on-surface-variant hover:text-on-surface cursor-pointer"
                >
                  Clear completed
                </button>
              )}
            </div>

            {downloadJobs.length === 0 ? (
              <EmptyState
                title="No downloads yet"
                description="Paste a direct video or audio link above to save it to your offline library or device."
              />
            ) : (
              <div className="space-y-2.5">
                {downloadJobs.map((job) => {
                  const isDownloading = job.status === 'downloading';
                  const isCompleted = job.status === 'completed';
                  const isCors = job.status === 'cors-blocked';
                  const isError = job.status === 'failed' || job.status === 'cancelled';

                  return (
                    <div
                      key={job.id}
                      className="rounded-2xl bg-surface-low p-4 space-y-3"
                    >
                      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
                        <div className="flex min-w-0 items-center gap-3">
                          <div
                            className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-xl ${
                              isCompleted
                                ? 'bg-emerald-500/15 text-emerald-400'
                                : isDownloading
                                ? 'bg-accent/15 text-accent'
                                : 'bg-surface-high text-on-surface-variant'
                            }`}
                          >
                            {isDownloading ? (
                              <Loader2 className="h-4.5 w-4.5 animate-spin" />
                            ) : isCompleted ? (
                              <CheckCircle2 className="h-4.5 w-4.5" />
                            ) : (
                              <AlertCircle className="h-4.5 w-4.5 text-error" />
                            )}
                          </div>

                          <div className="min-w-0">
                            <p className="truncate text-sm font-semibold text-on-surface">
                              {job.title}
                            </p>
                            <p className="mt-0.5 line-clamp-2 break-words font-mono text-xs text-on-surface-variant tabular-nums">
                              {isDownloading && (
                                <>
                                  {formatBytes(job.receivedBytes)}
                                  {job.totalBytes > 0
                                    ? ` / ${formatBytes(job.totalBytes)} (${job.progress}%)`
                                    : ''}
                                  {job.speedBps > 0
                                    ? ` · ${formatBytes(job.speedBps)}/s`
                                    : ''}
                                </>
                              )}
                              {isCompleted && (
                                <>Completed · {formatBytes(job.totalBytes || job.receivedBytes)}</>
                              )}
                              {(isCors || isError) && (job.error || 'Download stopped')}
                            </p>
                          </div>
                        </div>

                        <div className="flex shrink-0 flex-wrap items-center gap-1.5 self-end sm:self-auto">
                          {isDownloading && (
                            <button
                              type="button"
                              onClick={() => handleCancelJob(job.id)}
                              className="inline-flex h-8 items-center gap-1 rounded-full bg-surface-high px-3 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
                            >
                              <X className="h-3.5 w-3.5" />
                              <span>Cancel</span>
                            </button>
                          )}

                          {isCompleted && (
                            <>
                              <button
                                type="button"
                                onClick={() => handlePlayCompleted(job)}
                                className="inline-flex h-8 items-center gap-1.5 rounded-full bg-accent px-3.5 text-xs font-semibold text-accent-on-container hover:bg-accent-hover cursor-pointer"
                              >
                                <Play className="h-3 w-3 fill-current" />
                                <span>Play</span>
                              </button>
                              {downloadedBlobsRef.current.has(job.id) && (
                                <button
                                  type="button"
                                  aria-label="Save file to device"
                                  onClick={() => {
                                    const blob = downloadedBlobsRef.current.get(job.id);
                                    if (blob) triggerBrowserSave(blob, job.fileName);
                                  }}
                                  className="flex h-8 w-8 items-center justify-center rounded-full bg-surface-high text-on-surface-variant hover:bg-surface-highest hover:text-on-surface cursor-pointer"
                                >
                                  <HardDriveDownload className="h-3.5 w-3.5" />
                                </button>
                              )}
                            </>
                          )}

                          {isCors && (
                            <>
                              <button
                                type="button"
                                onClick={() =>
                                  launchStreamItem(
                                    job.url,
                                    job.title,
                                    detectCategory(job.url)
                                  )
                                }
                                className="inline-flex h-8 items-center gap-1.5 rounded-full bg-accent px-3.5 text-xs font-semibold text-accent-on-container hover:bg-accent-hover cursor-pointer"
                              >
                                <Play className="h-3 w-3 fill-current" />
                                <span>Stream instead</span>
                              </button>
                              <a
                                href={job.url}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="inline-flex h-8 items-center gap-1 rounded-full bg-surface-high px-3 text-xs font-semibold text-on-surface hover:bg-surface-highest"
                              >
                                <ExternalLink className="h-3 w-3" />
                                <span>Open link</span>
                              </a>
                            </>
                          )}

                          {isError && (
                            <button
                              type="button"
                              onClick={() => handleRetryJob(job)}
                              className="inline-flex h-8 items-center gap-1 rounded-full bg-surface-high px-3 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
                            >
                              <RotateCcw className="h-3 w-3" />
                              <span>Retry</span>
                            </button>
                          )}

                          {!isDownloading && (
                            <button
                              type="button"
                              aria-label="Remove download item"
                              onClick={() =>
                                onUpdateDownloadJobs((prev) =>
                                  prev.filter((j) => j.id !== job.id)
                                )
                              }
                              className="flex h-8 w-8 items-center justify-center rounded-full bg-surface-high text-on-surface-variant hover:bg-error/20 hover:text-error cursor-pointer"
                            >
                              <Trash2 className="h-3.5 w-3.5" />
                            </button>
                          )}
                        </div>
                      </div>

                      {isDownloading && (
                        <div className="h-1.5 w-full overflow-hidden rounded-full bg-surface-highest">
                          <div
                            className={`h-full rounded-full bg-accent transition-all duration-150 ${
                              job.totalBytes > 0 ? '' : 'w-1/3 animate-pulse'
                            }`}
                            style={
                              job.totalBytes > 0
                                ? { width: `${Math.max(2, job.progress)}%` }
                                : undefined
                            }
                          />
                        </div>
                      )}
                    </div>
                  );
                })}
              </div>
            )}
          </section>
        </div>
      )}
    </div>
  );
}
