import { useMemo, useState } from 'react';
import {
  ChevronRight,
  Eye,
  EyeOff,
  FileAudio,
  FileVideo,
  Folder,
  FolderPlus,
  Globe,
  HardDrive,
  Search,
  Upload,
  X,
} from 'lucide-react';
import type { AppSettings, BrowseEntry, MediaItem } from '../../core/types/media';
import { formatBytes, formatRelativeDate, formatTime } from '../../core/utils/format';
import { buildBrowseTree } from '../../services/sampleLibrary';
import { EmptyState, PermissionDeniedState } from '../../core/components/StateViews';

interface BrowseScreenProps {
  items: MediaItem[];
  recentOpenedIds: string[];
  settings: AppSettings;
  onToggleHidden: () => void;
  onOpenFiles: () => void;
  onOpenFolder: () => void;
  onOpenNetworkUrl: () => void;
  onPlayMedia: (item: MediaItem) => void;
  onRequestStoragePermission: () => void;
}

export function BrowseScreen({
  items,
  recentOpenedIds,
  settings,
  onToggleHidden,
  onOpenFiles,
  onOpenFolder,
  onOpenNetworkUrl,
  onPlayMedia,
  onRequestStoragePermission,
}: BrowseScreenProps) {
  const [pathStack, setPathStack] = useState<string[]>([]);
  const [query, setQuery] = useState('');

  const tree = useMemo(() => buildBrowseTree(items), [items]);

  const recentFiles = useMemo(() => {
    return recentOpenedIds
      .map((id) => items.find((i) => i.id === id))
      .filter((x): x is MediaItem => Boolean(x));
  }, [recentOpenedIds, items]);

  const currentEntries = useMemo<BrowseEntry[]>(() => {
    const q = query.trim().toLowerCase();
    if (q) {
      const flat: BrowseEntry[] = [];
      const walk = (nodes: BrowseEntry[]) => {
        for (const node of nodes) {
          if (!settings.showHiddenFiles && node.hidden) continue;
          if (node.name.toLowerCase().includes(q)) flat.push(node);
          if (node.children) walk(node.children);
        }
      };
      walk(tree);
      return flat;
    }

    let level = tree;
    for (const seg of pathStack) {
      const match = level.find((e) => e.isDirectory && e.name === seg);
      if (!match || !match.children) return [];
      level = match.children;
    }
    return level
      .filter((e) => settings.showHiddenFiles || !e.hidden)
      .sort((a, b) => {
        if (a.isDirectory !== b.isDirectory) return a.isDirectory ? -1 : 1;
        return a.name.localeCompare(b.name);
      });
  }, [tree, pathStack, query, settings.showHiddenFiles]);

  const handleEntryClick = (entry: BrowseEntry) => {
    if (entry.isDirectory) {
      setQuery('');
      setPathStack((prev) => [...prev, entry.name]);
      return;
    }
    if (entry.mediaId) {
      const media = items.find((i) => i.id === entry.mediaId);
      if (media) onPlayMedia(media);
    }
  };

  return (
    <div className="animate-kinetik-enter space-y-8">
      <header className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="font-display text-[28px] leading-[34px] font-bold tracking-tight text-on-surface md:text-[36px] md:leading-[42px]">
            Browse
          </h1>
          <p className="mt-1 text-sm text-on-surface-variant">
            Local storage, folders, and network streams
          </p>
        </div>

        <button
          type="button"
          onClick={onToggleHidden}
          className={`inline-flex h-10 items-center gap-2 self-start rounded-full px-4 text-xs font-semibold transition-colors cursor-pointer whitespace-nowrap sm:self-auto ${
            settings.showHiddenFiles
              ? 'bg-surface-highest text-accent'
              : 'bg-surface-low text-on-surface-variant hover:bg-surface-high hover:text-on-surface'
          }`}
        >
          {settings.showHiddenFiles ? (
            <Eye className="h-4 w-4" />
          ) : (
            <EyeOff className="h-4 w-4" />
          )}
          <span>{settings.showHiddenFiles ? 'Hidden files shown' : 'Show hidden files'}</span>
        </button>
      </header>

      {/* Quick open actions */}
      <section className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        <button
          type="button"
          onClick={onOpenFiles}
          className="flex items-center gap-3.5 rounded-2xl bg-surface-low p-4 text-left transition-colors hover:bg-surface-container cursor-pointer"
        >
          <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-accent text-accent-on-container">
            <Upload className="h-5 w-5" />
          </div>
          <div className="min-w-0">
            <p className="truncate text-sm font-semibold text-on-surface">Open file</p>
            <p className="truncate text-xs text-on-surface-variant">Video or audio from device</p>
          </div>
        </button>

        <button
          type="button"
          onClick={onOpenFolder}
          className="flex items-center gap-3.5 rounded-2xl bg-surface-low p-4 text-left transition-colors hover:bg-surface-container cursor-pointer"
        >
          <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-surface-high text-on-surface">
            <FolderPlus className="h-5 w-5" />
          </div>
          <div className="min-w-0">
            <p className="truncate text-sm font-semibold text-on-surface">Open folder</p>
            <p className="truncate text-xs text-on-surface-variant">Scan directory recursively</p>
          </div>
        </button>

        <button
          type="button"
          onClick={onOpenNetworkUrl}
          className="flex items-center gap-3.5 rounded-2xl bg-surface-low p-4 text-left transition-colors hover:bg-surface-container cursor-pointer"
        >
          <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-surface-high text-on-surface">
            <Globe className="h-5 w-5" />
          </div>
          <div className="min-w-0">
            <p className="truncate text-sm font-semibold text-on-surface">Open network URL</p>
            <p className="truncate text-xs text-on-surface-variant">HTTP or HTTPS stream</p>
          </div>
        </button>
      </section>

      {/* Recently opened */}
      {recentFiles.length > 0 && (
        <section>
          <h2 className="mb-3 font-display text-lg font-bold text-on-surface">
            Recently opened
          </h2>
          <div className="no-scrollbar -mx-4 flex gap-3 overflow-x-auto px-4 pb-1 md:mx-0 md:px-0">
            {recentFiles.map((file) => (
              <button
                key={file.id}
                type="button"
                onClick={() => onPlayMedia(file)}
                className="flex w-64 shrink-0 items-center gap-3 rounded-2xl bg-surface-low p-3.5 text-left transition-colors hover:bg-surface-container cursor-pointer"
              >
                <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-surface-high text-accent">
                  {file.kind === 'video' ? (
                    <FileVideo className="h-5 w-5" />
                  ) : (
                    <FileAudio className="h-5 w-5" />
                  )}
                </div>
                <div className="min-w-0 flex-1">
                  <p className="truncate text-sm font-semibold text-on-surface">
                    {file.title}
                  </p>
                  <p className="truncate font-mono text-[11px] text-on-surface-variant tabular-nums">
                    {formatTime(file.duration)} · {formatBytes(file.sizeBytes)}
                  </p>
                </div>
              </button>
            ))}
          </div>
        </section>
      )}

      {/* Storage explorer */}
      <section className="space-y-4">
        {settings.storagePermissionState === 'denied' ? (
          <PermissionDeniedState
            onRequestAgain={onRequestStoragePermission}
            onUseFallback={onOpenFiles}
          />
        ) : (
          <>
            <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
              {/* Breadcrumb */}
              <div className="flex flex-wrap items-center gap-1 text-sm">
                <button
                  type="button"
                  onClick={() => {
                    setPathStack([]);
                    setQuery('');
                  }}
                  className="inline-flex items-center gap-1.5 rounded-lg px-2 py-1 font-semibold text-on-surface hover:bg-surface-low cursor-pointer"
                >
                  <HardDrive className="h-4 w-4 text-accent" />
                  <span>Local storage</span>
                </button>
                {pathStack.map((seg, idx) => (
                  <div key={`${seg}-${idx}`} className="flex min-w-0 items-center gap-1">
                    <ChevronRight className="h-4 w-4 shrink-0 text-outline" />
                    <button
                      type="button"
                      onClick={() => setPathStack(pathStack.slice(0, idx + 1))}
                      className="max-w-[min(200px,55vw)] truncate rounded-lg px-2 py-1 font-medium text-on-surface-variant hover:bg-surface-low hover:text-on-surface cursor-pointer"
                    >
                      {seg}
                    </button>
                  </div>
                ))}
              </div>

              <div className="relative w-full sm:w-64">
                <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-outline" />
                <input
                  type="text"
                  value={query}
                  onChange={(e) => setQuery(e.target.value)}
                  placeholder="Search files"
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

            {currentEntries.length === 0 ? (
              <EmptyState
                title="Empty folder"
                description={
                  query
                    ? 'No files match this search term.'
                    : 'No visible media files in this directory.'
                }
                actionLabel={query ? 'Clear search' : 'Open file'}
                onAction={query ? () => setQuery('') : onOpenFiles}
              />
            ) : (
              <div className="divide-y divide-outline-variant/20 rounded-2xl bg-surface-low overflow-hidden">
                {currentEntries.map((entry) => (
                  <button
                    key={entry.id}
                    type="button"
                    onClick={() => handleEntryClick(entry)}
                    disabled={!entry.isDirectory && !entry.mediaId}
                    className={`flex w-full items-center gap-3.5 px-4 py-3 text-left transition-colors ${
                      entry.isDirectory || entry.mediaId
                        ? 'hover:bg-surface-container cursor-pointer'
                        : 'opacity-55 cursor-not-allowed'
                    }`}
                  >
                    <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-surface-high text-on-surface-variant">
                      {entry.isDirectory ? (
                        <Folder className="h-5 w-5 text-accent" />
                      ) : entry.kind === 'video' ? (
                        <FileVideo className="h-5 w-5" />
                      ) : (
                        <FileAudio className="h-5 w-5" />
                      )}
                    </div>
                    <div className="min-w-0 flex-1">
                      <p className="truncate text-sm font-semibold text-on-surface">
                        {entry.name}
                      </p>
                      <p className="truncate text-xs text-on-surface-variant tabular-nums">
                        {entry.isDirectory
                          ? `${(entry.children || []).filter((c) => settings.showHiddenFiles || !c.hidden).length} items`
                          : `${formatBytes(entry.sizeBytes || 0)} · ${formatRelativeDate(entry.modifiedAt)}`}
                        {entry.hidden ? ' · Hidden' : ''}
                      </p>
                    </div>
                    {entry.isDirectory && (
                      <ChevronRight className="h-4 w-4 shrink-0 text-outline" />
                    )}
                  </button>
                ))}
              </div>
            )}
          </>
        )}
      </section>
    </div>
  );
}
