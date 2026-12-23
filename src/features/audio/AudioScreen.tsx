import { useMemo, useState } from 'react';
import {
  Disc3,
  Folder,
  ListMusic,
  Play,
  Plus,
  Search,
  Trash2,
  User,
  X,
} from 'lucide-react';
import type {
  AppSettings,
  AudioSubTab,
  MediaItem,
  PlaybackHistoryEntry,
  Playlist,
} from '../../core/types/media';
import { formatBytes, formatTime } from '../../core/utils/format';
import { ArtworkFrame } from '../../core/components/ArtworkFrame';
import { MediaContextMenu } from '../../core/components/MediaContextMenu';
import { EmptyState } from '../../core/components/StateViews';

interface AudioScreenProps {
  items: MediaItem[];
  history: Record<string, PlaybackHistoryEntry>;
  playlists: Playlist[];
  settings: AppSettings;
  currentMediaId?: string;
  isPlaying: boolean;
  onPlay: (item: MediaItem, queue: MediaItem[]) => void;
  onOpenFiles: () => void;
  onRename: (item: MediaItem) => void;
  onInfo: (item: MediaItem) => void;
  onDelete: (item: MediaItem) => void;
  onShare: (item: MediaItem) => void;
  onAddToPlaylist: (item: MediaItem, playlistId: string) => void;
  onCreatePlaylist: () => void;
  onDeletePlaylist: (playlistId: string) => void;
  onRestoreDemo?: () => void;
}

const SUB_TABS: { id: AudioSubTab; label: string }[] = [
  { id: 'songs', label: 'Songs' },
  { id: 'folders', label: 'Folders' },
  { id: 'artists', label: 'Artists' },
  { id: 'albums', label: 'Albums' },
  { id: 'playlists', label: 'Playlists' },
];

export function AudioScreen({
  items,
  history,
  playlists,
  settings,
  currentMediaId,
  onPlay,
  onOpenFiles,
  onRename,
  onInfo,
  onDelete,
  onShare,
  onAddToPlaylist,
  onCreatePlaylist,
  onDeletePlaylist,
  onRestoreDemo,
}: AudioScreenProps) {
  const [subTab, setSubTab] = useState<AudioSubTab>('songs');
  const [query, setQuery] = useState('');
  const [selectedGroup, setSelectedGroup] = useState<string | null>(null);

  const tracks = useMemo(
    () =>
      items.filter(
        (i) => i.kind === 'audio' && (settings.showHiddenFiles || !i.hidden)
      ),
    [items, settings.showHiddenFiles]
  );

  const recentTracks = useMemo(() => {
    return tracks
      .map((item) => ({ item, entry: history[item.id] }))
      .filter((x) => x.entry && x.entry.lastPlayedAt > 0)
      .sort((a, b) => b.entry.lastPlayedAt - a.entry.lastPlayedAt)
      .slice(0, 6);
  }, [tracks, history]);

  const filteredTracks = useMemo(() => {
    const q = query.trim().toLowerCase();
    let list = tracks;
    if (selectedGroup) {
      if (subTab === 'folders') list = tracks.filter((t) => t.folder === selectedGroup);
      if (subTab === 'artists')
        list = tracks.filter((t) => (t.artist || 'Unknown artist') === selectedGroup);
      if (subTab === 'albums')
        list = tracks.filter((t) => (t.album || 'Single') === selectedGroup);
      if (subTab === 'playlists') {
        const pl = playlists.find((p) => p.id === selectedGroup);
        list = pl
          ? pl.mediaIds
              .map((id) => items.find((i) => i.id === id))
              .filter((x): x is MediaItem => Boolean(x))
          : [];
      }
    }
    if (q) {
      list = list.filter(
        (t) =>
          t.title.toLowerCase().includes(q) ||
          (t.artist || '').toLowerCase().includes(q) ||
          (t.album || '').toLowerCase().includes(q)
      );
    }
    return list;
  }, [tracks, items, playlists, query, selectedGroup, subTab]);

  const artists = useMemo(() => {
    const map = new Map<string, MediaItem[]>();
    for (const t of tracks) {
      const name = t.artist || 'Unknown artist';
      map.set(name, [...(map.get(name) || []), t]);
    }
    return Array.from(map.entries());
  }, [tracks]);

  const albums = useMemo(() => {
    const map = new Map<string, MediaItem[]>();
    for (const t of tracks) {
      const name = t.album || 'Single';
      map.set(name, [...(map.get(name) || []), t]);
    }
    return Array.from(map.entries());
  }, [tracks]);

  const folders = useMemo(() => {
    const map = new Map<string, MediaItem[]>();
    for (const t of tracks) {
      map.set(t.folder, [...(map.get(t.folder) || []), t]);
    }
    return Array.from(map.entries());
  }, [tracks]);

  return (
    <div className="animate-kinetik-enter space-y-8">
      {/* Header */}
      <header className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="font-display text-[28px] leading-[34px] font-bold tracking-tight text-on-surface md:text-[36px] md:leading-[42px]">
            Audio
          </h1>
          <p className="mt-1 text-sm text-on-surface-variant tabular-nums">
            {tracks.length} {tracks.length === 1 ? 'track' : 'tracks'} ·{' '}
            {formatBytes(tracks.reduce((s, i) => s + i.sizeBytes, 0))}
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={onCreatePlaylist}
            className="inline-flex h-10 items-center justify-center gap-2 rounded-full bg-surface-high px-4 text-sm font-semibold text-on-surface transition-colors hover:bg-surface-highest cursor-pointer whitespace-nowrap"
          >
            <ListMusic className="h-4 w-4 text-on-surface-variant" />
            <span>New playlist</span>
          </button>
          <button
            type="button"
            onClick={onOpenFiles}
            className="inline-flex h-10 items-center justify-center gap-2 rounded-full bg-accent px-5 text-sm font-semibold text-accent-on-container transition-colors hover:bg-accent-hover cursor-pointer whitespace-nowrap"
          >
            <Plus className="h-4 w-4" strokeWidth={2.5} />
            <span>Add audio</span>
          </button>
        </div>
      </header>

      {/* Recently played audio */}
      {recentTracks.length > 0 && !query && !selectedGroup && (
        <section aria-label="Recently played audio">
          <h2 className="mb-3 font-display text-lg font-bold text-on-surface">
            Recently played
          </h2>
          <div className="no-scrollbar -mx-4 flex gap-3 overflow-x-auto px-4 pb-2 md:mx-0 md:px-0">
            {recentTracks.map(({ item, entry }) => {
              const progress =
                entry.duration > 0 ? entry.position / entry.duration : 0;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => onPlay(item, tracks)}
                  className="group w-[132px] shrink-0 text-left sm:w-[148px] cursor-pointer"
                >
                  <ArtworkFrame
                    src={item.thumbnailUrl}
                    alt={item.title}
                    kind="audio"
                    aspectClass="aspect-square"
                    progress={progress}
                  >
                    <div className="absolute right-2 bottom-2 flex h-7 w-7 items-center justify-center rounded-full bg-obsidian/90 text-on-surface transition-transform duration-150 group-hover:scale-105 group-hover:bg-accent group-hover:text-accent-on-container">
                      <Play className="h-3.5 w-3.5 fill-current ml-0.5" />
                    </div>
                  </ArtworkFrame>
                  <p className="mt-2 truncate text-xs font-semibold text-on-surface">
                    {item.title}
                  </p>
                  <p className="truncate text-[11px] text-on-surface-variant">
                    {item.artist || 'Unknown artist'}
                  </p>
                </button>
              );
            })}
          </div>
        </section>
      )}

      {/* Sub-tabs & search */}
      <section className="space-y-4">
        <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
          <div className="no-scrollbar flex items-center gap-1 overflow-x-auto rounded-full bg-surface-low p-1 self-start max-w-full">
            {SUB_TABS.map((tab) => {
              const active = subTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => {
                    setSubTab(tab.id);
                    setSelectedGroup(null);
                  }}
                  className={`rounded-full px-4 py-1.5 text-xs font-semibold transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                    active
                      ? 'bg-surface-highest text-on-surface'
                      : 'text-on-surface-variant hover:text-on-surface'
                  }`}
                >
                  {tab.label}
                </button>
              );
            })}
          </div>

          <div className="relative w-full lg:w-64">
            <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-outline" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search tracks, artists"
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
        </div>

        {selectedGroup && (
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setSelectedGroup(null)}
              className="inline-flex items-center gap-1.5 rounded-full bg-surface-high px-3.5 py-1.5 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <span>Back to {subTab}</span>
              <X className="h-3 w-3" />
            </button>
          </div>
        )}

        {tracks.length === 0 && subTab !== 'playlists' ? (
          <EmptyState
            title="No audio files in library"
            description="Open local music, podcasts, or lossless recordings to play with equaliser presets."
            actionLabel="Add audio files"
            onAction={onOpenFiles}
            secondaryLabel={onRestoreDemo ? 'Restore sample library' : undefined}
            onSecondary={onRestoreDemo}
          />
        ) : subTab === 'artists' && !selectedGroup ? (
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {artists.map(([name, list]) => (
              <button
                key={name}
                type="button"
                onClick={() => setSelectedGroup(name)}
                className="flex items-center gap-4 rounded-2xl bg-surface-low p-4 text-left transition-colors hover:bg-surface-container cursor-pointer"
              >
                <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-surface-high text-on-surface-variant">
                  <User className="h-5 w-5" />
                </div>
                <div className="min-w-0 flex-1">
                  <p className="truncate font-semibold text-on-surface">{name}</p>
                  <p className="text-xs text-on-surface-variant tabular-nums">
                    {list.length} {list.length === 1 ? 'track' : 'tracks'}
                  </p>
                </div>
              </button>
            ))}
          </div>
        ) : subTab === 'albums' && !selectedGroup ? (
          <div className="grid grid-cols-2 gap-5 sm:grid-cols-3 lg:grid-cols-4">
            {albums.map(([name, list]) => (
              <button
                key={name}
                type="button"
                onClick={() => setSelectedGroup(name)}
                className="group text-left cursor-pointer"
              >
                <ArtworkFrame
                  src={list[0]?.thumbnailUrl}
                  alt={name}
                  kind="audio"
                  aspectClass="aspect-square"
                />
                <p className="mt-2.5 truncate text-sm font-semibold text-on-surface">
                  {name}
                </p>
                <p className="truncate text-xs text-on-surface-variant tabular-nums">
                  {list[0]?.artist || 'Various'} · {list.length}{' '}
                  {list.length === 1 ? 'track' : 'tracks'}
                </p>
              </button>
            ))}
          </div>
        ) : subTab === 'folders' && !selectedGroup ? (
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {folders.map(([folder, list]) => (
              <button
                key={folder}
                type="button"
                onClick={() => setSelectedGroup(folder)}
                className="flex items-center gap-4 rounded-2xl bg-surface-low p-4 text-left transition-colors hover:bg-surface-container cursor-pointer"
              >
                <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl bg-surface-high text-accent">
                  <Folder className="h-5 w-5" />
                </div>
                <div className="min-w-0 flex-1">
                  <p className="truncate font-semibold text-on-surface">
                    {folder.split('/').pop()}
                  </p>
                  <p className="truncate text-xs text-on-surface-variant tabular-nums">
                    {list.length} {list.length === 1 ? 'track' : 'tracks'} ·{' '}
                    {formatBytes(list.reduce((s, i) => s + i.sizeBytes, 0))}
                  </p>
                </div>
              </button>
            ))}
          </div>
        ) : subTab === 'playlists' && !selectedGroup ? (
          playlists.length === 0 ? (
            <EmptyState
              title="No playlists yet"
              description="Group your favorite tracks or reference reels into custom playlists."
              actionLabel="Create playlist"
              onAction={onCreatePlaylist}
            />
          ) : (
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {playlists.map((pl) => {
                const count = pl.mediaIds.filter((id) =>
                  items.some((i) => i.id === id)
                ).length;
                return (
                  <div
                    key={pl.id}
                    className="flex items-start justify-between gap-3 rounded-2xl bg-surface-low p-5 transition-colors hover:bg-surface-container"
                  >
                    <button
                      type="button"
                      onClick={() => setSelectedGroup(pl.id)}
                      className="flex min-w-0 flex-1 items-start gap-3.5 text-left cursor-pointer"
                    >
                      <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-surface-high text-accent">
                        <Disc3 className="h-5 w-5" />
                      </div>
                      <div className="min-w-0">
                        <p className="truncate font-semibold text-on-surface">
                          {pl.name}
                        </p>
                        {pl.description && (
                          <p className="mt-0.5 line-clamp-1 text-xs text-on-surface-variant">
                            {pl.description}
                          </p>
                        )}
                        <p className="mt-1 text-xs text-outline tabular-nums">
                          {count} {count === 1 ? 'item' : 'items'}
                        </p>
                      </div>
                    </button>
                    <button
                      type="button"
                      aria-label={`Delete playlist ${pl.name}`}
                      onClick={() => onDeletePlaylist(pl.id)}
                      className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full text-outline hover:bg-error-container/40 hover:text-error cursor-pointer"
                    >
                      <Trash2 className="h-4 w-4" />
                    </button>
                  </div>
                );
              })}
            </div>
          )
        ) : (
          <div className="divide-y divide-outline-variant/20 rounded-2xl bg-surface-low overflow-hidden">
            {filteredTracks.map((item) => {
              const active = currentMediaId === item.id;
              return (
                <div
                  key={item.id}
                  role="button"
                  tabIndex={0}
                  onClick={() => onPlay(item, filteredTracks)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.preventDefault();
                      onPlay(item, filteredTracks);
                    }
                  }}
                  className={`flex items-center gap-3.5 px-4 transition-colors hover:bg-surface-container cursor-pointer ${
                    settings.compactListRows ? 'py-2' : 'py-3'
                  }`}
                >
                  {settings.showThumbnailsInList && (
                    <div className="h-12 w-12 shrink-0">
                      <ArtworkFrame
                        src={item.thumbnailUrl}
                        alt={item.title}
                        kind="audio"
                        aspectClass="aspect-square"
                        roundedClass="rounded-xl"
                      />
                    </div>
                  )}
                  <div className="min-w-0 flex-1">
                    <p
                      className={`truncate text-sm font-semibold ${
                        active ? 'text-accent' : 'text-on-surface'
                      }`}
                    >
                      {item.title}
                    </p>
                    <p className="mt-0.5 truncate text-xs text-on-surface-variant">
                      {item.artist || 'Unknown artist'}
                      {item.album ? ` · ${item.album}` : ''}
                      {item.codec ? ` · ${item.codec}` : ''}
                      {item.sampleRateHz
                        ? ` · ${(item.sampleRateHz / 1000).toFixed(item.sampleRateHz % 1000 === 0 ? 0 : 1)} kHz`
                        : ''}
                    </p>
                  </div>
                  <span className="hidden shrink-0 font-mono text-xs text-on-surface-variant tabular-nums sm:inline">
                    {formatTime(item.duration)}
                  </span>
                  <MediaContextMenu
                    item={item}
                    playlists={playlists}
                    onPlay={() => onPlay(item, filteredTracks)}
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
