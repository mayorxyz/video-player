import { useState, useRef, useEffect } from 'react';
import {
  Info,
  ListPlus,
  MoreVertical,
  Pencil,
  Play,
  Share2,
  Trash2,
} from 'lucide-react';
import type { MediaItem, Playlist } from '../types/media';

interface MediaContextMenuProps {
  item: MediaItem;
  playlists: Playlist[];
  onPlay: () => void;
  onRename: () => void;
  onInfo: () => void;
  onDelete: () => void;
  onShare: () => void;
  onAddToPlaylist: (playlistId: string) => void;
}

export function MediaContextMenu({
  playlists,
  onPlay,
  onRename,
  onInfo,
  onDelete,
  onShare,
  onAddToPlaylist,
}: MediaContextMenuProps) {
  const [open, setOpen] = useState(false);
  const [showPlaylists, setShowPlaylists] = useState(false);
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    const onOutside = (e: MouseEvent) => {
      if (ref.current && !ref.current.contains(e.target as Node)) {
        setOpen(false);
        setShowPlaylists(false);
      }
    };
    document.addEventListener('mousedown', onOutside);
    return () => document.removeEventListener('mousedown', onOutside);
  }, [open]);

  return (
    <div ref={ref} className="relative" onClick={(e) => e.stopPropagation()}>
      <button
        type="button"
        aria-label="More options"
        onClick={() => {
          setOpen((v) => !v);
          setShowPlaylists(false);
        }}
        className="flex h-9 w-9 items-center justify-center rounded-full text-on-surface-variant transition-colors hover:bg-surface-high hover:text-on-surface cursor-pointer"
      >
        <MoreVertical className="h-4 w-4" />
      </button>

      {open && (
        <div className="animate-kinetik-scale absolute right-0 top-10 z-40 w-48 rounded-2xl bg-surface-high p-1.5 shadow-dock">
          <button
            type="button"
            onClick={() => {
              setOpen(false);
              onPlay();
            }}
            className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            <Play className="h-4 w-4 text-accent" />
            <span>Play</span>
          </button>
          <button
            type="button"
            onClick={() => {
              setOpen(false);
              onRename();
            }}
            className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            <Pencil className="h-4 w-4 text-on-surface-variant" />
            <span>Rename</span>
          </button>
          <button
            type="button"
            onClick={() => setShowPlaylists((v) => !v)}
            className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            <ListPlus className="h-4 w-4 text-on-surface-variant" />
            <span>Add to playlist</span>
          </button>
          {showPlaylists && (
            <div className="my-1 ml-3 border-l border-outline-variant/40 pl-2">
              {playlists.length === 0 ? (
                <p className="px-2 py-1 text-xs text-outline">No playlists yet</p>
              ) : (
                playlists.map((pl) => (
                  <button
                    key={pl.id}
                    type="button"
                    onClick={() => {
                      onAddToPlaylist(pl.id);
                      setOpen(false);
                      setShowPlaylists(false);
                    }}
                    className="block w-full truncate rounded-lg px-2 py-1.5 text-left text-xs text-on-surface-variant hover:bg-surface-highest hover:text-on-surface cursor-pointer"
                  >
                    {pl.name}
                  </button>
                ))
              )}
            </div>
          )}
          <button
            type="button"
            onClick={() => {
              setOpen(false);
              onInfo();
            }}
            className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            <Info className="h-4 w-4 text-on-surface-variant" />
            <span>Info</span>
          </button>
          <button
            type="button"
            onClick={() => {
              setOpen(false);
              onShare();
            }}
            className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            <Share2 className="h-4 w-4 text-on-surface-variant" />
            <span>Share</span>
          </button>
          <div className="my-1 h-px bg-outline-variant/30" />
          <button
            type="button"
            onClick={() => {
              setOpen(false);
              onDelete();
            }}
            className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-error hover:bg-error-container/40 cursor-pointer"
          >
            <Trash2 className="h-4 w-4" />
            <span>Delete</span>
          </button>
        </div>
      )}
    </div>
  );
}
