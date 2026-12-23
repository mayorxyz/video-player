import { useMemo, useState } from 'react';
import {
  ArrowLeft,
  Folder,
  LayoutGrid,
  List,
  Play,
  Search,
  X,
} from 'lucide-react';
import type {
  AppSettings,
  MediaItem,
  PlaybackHistoryEntry,
  Playlist,
  SortOption,
  ViewMode,
} from '../../core/types/media';
import {
  formatBytes,
  formatResolution,
  formatTime,
} from '../../core/utils/format';
import { ArtworkFrame } from '../../core/components/ArtworkFrame';
import { CustomSelect } from '../../core/components/CustomSelect';
import { MediaContextMenu } from '../../core/components/MediaContextMenu';
import { EmptyState, LoadingState } from '../../core/components/StateViews';

const SORT_OPTIONS: { value: SortOption; label: string; description: string }[] = [
  { value: 'date', label: 'Recent', description: 'Newest added first' },
  { value: 'title', label: 'Title', description: 'Alphabetical A–Z' },
  { value: 'duration', label: 'Duration', description: 'Longest first' },
  { value: 'size', label: 'Size', description: 'Largest files first' },
];

interface VideoScreenProps {
  items: MediaItem[];
  history: Record<string, PlaybackHistoryEntry>;
  playlists: Playlist[];
  settings: AppSettings;
  isScanning: boolean;
  onPlay: (item: MediaItem, queue: MediaItem[]) => void;
  onOpenFiles: () => void;
  onAddToQueue: (item: MediaItem) => void;
  onMarkPlayed: (item: MediaItem) => void;
  onMarkUnplayed: (item: MediaItem) => void;
  onRename: (item: MediaItem) => void;
  onInfo: (item: MediaItem) => void;
  onDelete: (item: MediaItem) => void;
  onShare: (item: MediaItem) => void;
  onAddToPlaylist: (item: MediaItem, playlistId: string) => void;
  onRestoreDemo?: () => void;
}

export function VideoScreen({
  items,
  history,
  playlists,
  settings,
  isScanning,
  onPlay,
  onOpenFiles,
  onAddToQueue,
  onMarkPlayed,
  onMarkUnplayed,
  onRename,
  onInfo,
  onDelete,
  onShare,
  onAddToPlaylist,
  onRestoreDemo,
}: VideoScreenProps) {
  const [selectedFolder, setSelectedFolder] = useState<string | null>(null);
  const [query, setQuery] = useState('');
  const [sortBy, setSortBy] = useState<SortOption>('date');
  const [viewMode, setViewMode] = useState<ViewMode>('grid');

  const videos = useMemo(
    () =>
      items.filter(
        (i) => i.kind === 'video' && (settings.showHiddenFiles || !i.hidden)
      ),
    [items, settings.showHiddenFiles]
  );

  const recentVideos = useMemo(() => {
    return videos
      .map((item) => ({ item, entry: history[item.id] }))
      .filter((x) => x.entry && x.entry.lastPlayedAt > 0)
      .sort((a, b) => b.entry.lastPlayedAt - a.entry.lastPlayedAt)
      .slice(0, 6);
  }, [videos, history]);

  const folders = useMemo(() => {
    const map = new Map<string, MediaItem[]>();
    for (const v of videos) {
      const list = map.get(v.folder) || [];
      list.push(v);
      map.set(v.folder, list);
    }
    return Array.from(map.entries()).map(([folder, list]) => {
      const firstWithThumb = list.find((v) => Boolean(v.thumbnailUrl)) || list[0];
      return {
        folder,
        name: folder.split('/').pop() || folder,
        items: list,
        previewUrl: firstWithThumb?.thumbnailUrl,
        previewAlt: firstWithThumb?.title || folder,
        totalSize: list.reduce((sum, i) => sum + i.sizeBytes, 0),
        latestAddedAt: Math.max(...list.map((i) => i.addedAt)),
      };
    }).sort((a, b) => {
      switch (sortBy) {
        case 'title':
          return a.name.localeCompare(b.name);
        case 'size':
          return b.totalSize - a.totalSize;
        case 'duration':
          return (
            b.items.reduce((s, i) => s + i.duration, 0) -
            a.items.reduce((s, i) => s + i.duration, 0)
          );
        case 'date':
        default:
          return b.latestAddedAt - a.latestAddedAt;
      }
    });
  }, [videos, sortBy]);

  const filteredVideos = useMemo(() => {
    let list = selectedFolder
      ? videos.filter((v) => v.folder === selectedFolder)
      : videos;

    const q = query.trim().toLowerCase();
    if (q) {
      list = list.filter(
        (v) =>
          v.title.toLowerCase().includes(q) ||
          v.fileName.toLowerCase().includes(q) ||
          v.folder.toLowerCase().includes(q)
      );
    }

    const sorted = [...list];
    sorted.sort((a, b) => {
      switch (sortBy) {
        case 'title':
          return a.title.localeCompare(b.title);
        case 'duration':
          return b.duration - a.duration;
        case 'size':
          return b.sizeBytes - a.sizeBytes;
        case 'date':
        default:
          return b.addedAt - a.addedAt;
      }
    });
    return sorted;
  }, [videos, selectedFolder, query, sortBy]);

  if (isScanning) {
    return <LoadingState label="Indexing video library..." />;
  }

  return (
    <div className="animate-kinetik-enter space-y-8">
      {/* Header */}
      <header className="flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
        <div>
          <h1 className="font-display text-[28px] leading-[34px] font-bold tracking-tight text-on-surface md:text-[36px] md:leading-[42px]">
            Video
          </h1>
          <p className="mt-1 text-sm text-on-surface-variant tabular-nums">
            {videos.length} {videos.length === 1 ? 'file' : 'files'} ·{' '}
            {formatBytes(videos.reduce((s, i) => s + i.sizeBytes, 0))}
          </p>
        </div>

        {/* Search, sort, view mode */}
        <div className="flex flex-wrap items-center gap-2">
          <div className="relative min-w-0 flex-1 basis-[180px] sm:basis-auto sm:w-60 sm:flex-none">
            <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-outline" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search videos"
              className="h-9 w-full rounded-full bg-surface-low pl-9 pr-8 text-sm text-on-surface placeholder:text-outline outline-none focus:ring-1 focus:ring-accent"
            />
            {query && (
              <button
                type="button"
                aria-label="Clear search"
                onClick={() => setQuery('')}
                className="absolute right-2.5 top-1/2 -translate-y-1/2 text-outline hover:text-on-surface cursor-pointer"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            )}
          </div>

          <CustomSelect<SortOption>
            ariaLabel="Sort videos"
            value={sortBy}
            options={SORT_OPTIONS}
            onChange={setSortBy}
            align="right"
          />

          <div className="flex items-center rounded-full bg-surface-low p-0.5">
            <button
              type="button"
              aria-label="Grid view"
              onClick={() => setViewMode('grid')}
              className={`flex h-8 w-8 items-center justify-center rounded-full transition-colors cursor-pointer ${
                viewMode === 'grid'
                  ? 'bg-surface-highest text-on-surface'
                  : 'text-outline hover:text-on-surface'
              }`}
            >
              <LayoutGrid className="h-4 w-4" />
            </button>
            <button
              type="button"
              aria-label="List view"
              onClick={() => setViewMode('list')}
              className={`flex h-8 w-8 items-center justify-center rounded-full transition-colors cursor-pointer ${
                viewMode === 'list'
                  ? 'bg-surface-highest text-on-surface'
                  : 'text-outline hover:text-on-surface'
              }`}
            >
              <List className="h-4 w-4" />
            </button>
          </div>
        </div>
      </header>

      {/* Recently played row */}
      {recentVideos.length > 0 && !query && !selectedFolder && (
        <section aria-label="Recently played videos">
          <h2 className="mb-3 font-display text-lg font-bold text-on-surface">
            Continue watching
          </h2>
          <div className="no-scrollbar -mx-4 flex gap-3 overflow-x-auto px-4 pb-2 md:mx-0 md:px-0">
            {recentVideos.map(({ item, entry }) => {
              const progress =
                entry.duration > 0 ? entry.position / entry.duration : 0;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => onPlay(item, videos)}
                  className="group w-[132px] shrink-0 text-left sm:w-[148px] cursor-pointer"
                >
                  <ArtworkFrame
                    src={item.thumbnailUrl}
                    alt={item.title}
                    kind="video"
                    aspectClass="aspect-square"
                    roundedClass="rounded-2xl"
                    progress={progress}
                  >
                    <div className="absolute inset-0 bg-gradient-to-t from-player-black/80 via-player-black/15 to-transparent" />
                    <div className="absolute right-2 bottom-2 flex h-7 w-7 items-center justify-center rounded-full bg-obsidian/90 text-on-surface transition-transform duration-150 group-hover:scale-105 group-hover:bg-accent group-hover:text-accent-on-container">
                      <Play className="h-3.5 w-3.5 fill-current ml-0.5" />
                    </div>
                  </ArtworkFrame>
                  <div className="mt-2 space-y-0.5">
                    <p className="truncate text-xs font-semibold text-on-surface">
                      {item.title}
                    </p>
                    <p className="truncate font-mono text-[11px] text-on-surface-variant tabular-nums">
                      {formatTime(entry.position)} / {formatTime(item.duration)}
                    </p>
                  </div>
                </button>
              );
            })}
          </div>
        </section>
      )}

      {/* Unified folders & videos library */}
      <section className="space-y-4">
        {selectedFolder && (
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setSelectedFolder(null)}
              className="inline-flex items-center gap-2 rounded-full bg-surface-high px-3.5 py-1.5 text-xs font-semibold text-on-surface transition-colors hover:bg-surface-highest cursor-pointer"
            >
              <ArrowLeft className="h-3.5 w-3.5 text-accent" />
              <span className="max-w-[min(200px,60vw)] truncate">
                {selectedFolder.split('/').pop()}
              </span>
              <span className="font-mono text-[11px] text-on-surface-variant tabular-nums">
                ({filteredVideos.length})
              </span>
            </button>
          </div>
        )}

        {/* Empty state */}
        {videos.length === 0 ? (
          <EmptyState
            title="No videos in library"
            description="Open local video files or folders to start watching with subtitles and resume tracking."
            actionLabel="Add video files"
            onAction={onOpenFiles}
            secondaryLabel={onRestoreDemo ? 'Restore sample library' : undefined}
            onSecondary={onRestoreDemo}
          />
        ) : filteredVideos.length === 0 ? (
          <EmptyState
            title="No matching videos"
            description="Try clearing your search query or switching folders."
            actionLabel="Clear search"
            onAction={() => {
              setQuery('');
              setSelectedFolder(null);
            }}
          />
        ) : viewMode === 'grid' ? (
          <div className="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
            {/* Folder cards with first video's preview image */}
            {!selectedFolder &&
              !query &&
              folders.map((group) => (
                <button
                  key={group.folder}
                  type="button"
                  onClick={() => setSelectedFolder(group.folder)}
                  className="group cursor-pointer text-left outline-none focus-visible:ring-2 focus-visible:ring-accent rounded-2xl"
                >
                  <div className="relative pt-1.5">
                    {/* Subtle stacked folder lip behind preview */}
                    <div
                      aria-hidden="true"
                      className="pointer-events-none absolute top-0 inset-x-3 h-3 rounded-t-xl bg-surface-highest/80 transition-transform duration-150 group-hover:-translate-y-0.5"
                    />
                    <ArtworkFrame
                      src={group.previewUrl}
                      alt={group.previewAlt}
                      kind="video"
                      roundedClass="rounded-2xl"
                    >
                      <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-player-black/75 via-transparent to-transparent" />
                      <div className="pointer-events-none absolute bottom-2.5 left-2.5 inline-flex items-center gap-1.5 rounded-full bg-obsidian/85 px-2.5 py-1 text-[11px] font-semibold text-on-surface backdrop-blur-sm ring-1 ring-white/10">
                        <Folder className="h-3 w-3 text-accent" strokeWidth={2} />
                        <span className="font-mono tabular-nums">
                          {group.items.length}
                        </span>
                      </div>
                    </ArtworkFrame>
                  </div>

                  <div className="mt-2.5 min-w-0">
                    <h3 className="truncate text-sm font-semibold text-on-surface">
                      {group.name}
                    </h3>
                    <p className="mt-0.5 truncate text-xs text-on-surface-variant tabular-nums">
                      Folder · {group.items.length}{' '}
                      {group.items.length === 1 ? 'video' : 'videos'} ·{' '}
                      {formatBytes(group.totalSize)}
                    </p>
                  </div>
                </button>
              ))}

            {/* Individual video cards */}
            {filteredVideos.map((item) => {
              const entry = history[item.id];
              const progress =
                entry && entry.duration > 0
                  ? entry.position / entry.duration
                  : 0;
              const res = formatResolution(item.width, item.height);
              return (
                <div
                  key={item.id}
                  role="button"
                  tabIndex={0}
                  onClick={() => onPlay(item, filteredVideos)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.preventDefault();
                      onPlay(item, filteredVideos);
                    }
                  }}
                  className="group cursor-pointer text-left outline-none focus-visible:ring-2 focus-visible:ring-accent rounded-2xl"
                >
                  <ArtworkFrame
                    src={item.thumbnailUrl}
                    alt={item.title}
                    kind="video"
                    progress={progress}
                  >
                    <div className="pointer-events-none absolute bottom-2.5 right-2.5 rounded-md bg-player-black/80 px-2 py-0.5 font-mono text-[11px] font-medium text-on-surface tabular-nums">
                      {formatTime(item.duration)}
                    </div>
                  </ArtworkFrame>

                  <div className="mt-2.5 flex items-start justify-between gap-2">
                    <div className="min-w-0 flex-1">
                      <h3 className="truncate text-sm font-semibold text-on-surface">
                        {item.title}
                      </h3>
                      <p className="mt-0.5 truncate text-xs text-on-surface-variant tabular-nums">
                        {res ? `${res} · ` : ''}
                        {formatBytes(item.sizeBytes)}
                        {item.codec ? ` · ${item.codec}` : ''}
                      </p>
                    </div>
                    <MediaContextMenu
                      item={item}
                      playlists={playlists}
                      onPlay={() => onPlay(item, filteredVideos)}
                      onAddToQueue={() => onAddToQueue(item)}
                      onMarkPlayed={() => onMarkPlayed(item)}
                      onMarkUnplayed={() => onMarkUnplayed(item)}
                      onRename={() => onRename(item)}
                      onInfo={() => onInfo(item)}
                      onDelete={() => onDelete(item)}
                      onShare={() => onShare(item)}
                      onAddToPlaylist={(pid) => onAddToPlaylist(item, pid)}
                    />
                  </div>
                </div>
              );
            })}
          </div>
        ) : (
          <div className="divide-y divide-outline-variant/20 rounded-2xl bg-surface-low">
            {/* Folder rows with first video's preview image */}
            {!selectedFolder &&
              !query &&
              folders.map((group) => (
                <button
                  key={group.folder}
                  type="button"
                  onClick={() => setSelectedFolder(group.folder)}
                  className={`group flex w-full items-center gap-4 px-4 text-left transition-colors hover:bg-surface-container cursor-pointer ${
                    settings.compactListRows ? 'py-2' : 'py-3'
                  }`}
                >
                  <div className="relative w-28 shrink-0 sm:w-32">
                    <ArtworkFrame
                      src={group.previewUrl}
                      alt={group.previewAlt}
                      kind="video"
                      roundedClass="rounded-xl"
                    >
                      <div className="pointer-events-none absolute bottom-1.5 left-1.5 inline-flex items-center gap-1 rounded-full bg-obsidian/85 px-2 py-0.5 text-[10px] font-semibold text-on-surface backdrop-blur-sm">
                        <Folder className="h-2.5 w-2.5 text-accent" strokeWidth={2.2} />
                        <span className="font-mono tabular-nums">
                          {group.items.length}
                        </span>
                      </div>
                    </ArtworkFrame>
                  </div>
                  <div className="min-w-0 flex-1">
                    <h3 className="truncate text-sm font-semibold text-on-surface">
                      {group.name}
                    </h3>
                    <p className="mt-0.5 truncate text-xs text-on-surface-variant tabular-nums">
                      Folder · {group.items.length}{' '}
                      {group.items.length === 1 ? 'video' : 'videos'} ·{' '}
                      {formatBytes(group.totalSize)}
                    </p>
                  </div>
                </button>
              ))}

            {filteredVideos.map((item) => {
              const entry = history[item.id];
              const progress =
                entry && entry.duration > 0
                  ? entry.position / entry.duration
                  : 0;
              const res = formatResolution(item.width, item.height);
              return (
                <div
                  key={item.id}
                  role="button"
                  tabIndex={0}
                  onClick={() => onPlay(item, filteredVideos)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.preventDefault();
                      onPlay(item, filteredVideos);
                    }
                  }}
                  className={`group flex items-center gap-4 px-4 transition-colors hover:bg-surface-container cursor-pointer ${
                    settings.compactListRows ? 'py-2' : 'py-3'
                  }`}
                >
                  {settings.showThumbnailsInList && (
                    <div className="w-28 shrink-0 sm:w-32">
                      <ArtworkFrame
                        src={item.thumbnailUrl}
                        alt={item.title}
                        kind="video"
                        roundedClass="rounded-xl"
                        progress={progress}
                      />
                    </div>
                  )}
                  <div className="min-w-0 flex-1">
                    <h3 className="truncate text-sm font-semibold text-on-surface">
                      {item.title}
                    </h3>
                    <p className="mt-0.5 truncate text-xs text-on-surface-variant tabular-nums">
                      <span className="font-mono">{formatTime(item.duration)}</span>
                      {res ? ` · ${res}` : ''}
                      {` · ${formatBytes(item.sizeBytes)}`}
                    </p>
                  </div>
                  <MediaContextMenu
                    item={item}
                    playlists={playlists}
                    onPlay={() => onPlay(item, filteredVideos)}
                    onAddToQueue={() => onAddToQueue(item)}
                    onMarkPlayed={() => onMarkPlayed(item)}
                    onMarkUnplayed={() => onMarkUnplayed(item)}
                    onRename={() => onRename(item)}
                    onInfo={() => onInfo(item)}
                    onDelete={() => onDelete(item)}
                    onShare={() => onShare(item)}
                    onAddToPlaylist={(pid) => onAddToPlaylist(item, pid)}
                  />
                </div>
              );
            })}
          </div>
        )}
      </section>
    </div>
  );
}
