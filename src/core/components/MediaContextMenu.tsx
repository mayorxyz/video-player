import { useState, useRef, useEffect, useLayoutEffect, useCallback } from 'react';
import { createPortal } from 'react-dom';
import {
  CheckCircle2,
  Circle,
  Info,
  ListEnd,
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
  onAddToQueue: () => void;
  onMarkPlayed: () => void;
  onMarkUnplayed: () => void;
  onRename: () => void;
  onInfo: () => void;
  onDelete: () => void;
  onShare: () => void;
  onAddToPlaylist: (playlistId: string) => void;
}

const VIEWPORT_MARGIN = 12;

export function MediaContextMenu({
  playlists,
  onPlay,
  onAddToQueue,
  onMarkPlayed,
  onMarkUnplayed,
  onRename,
  onInfo,
  onDelete,
  onShare,
  onAddToPlaylist,
}: MediaContextMenuProps) {
  const [open, setOpen] = useState(false);
  const [showPlaylists, setShowPlaylists] = useState(false);
  const [menuStyle, setMenuStyle] = useState<React.CSSProperties>({
    position: 'fixed',
    top: -9999,
    left: -9999,
    visibility: 'hidden',
  });
  const triggerRef = useRef<HTMLButtonElement>(null);
  const menuRef = useRef<HTMLDivElement>(null);

  const reposition = useCallback(() => {
    const trigger = triggerRef.current;
    const menu = menuRef.current;
    if (!trigger || !menu) return;

    const triggerRect = trigger.getBoundingClientRect();
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const maxW = Math.min(208, vw - VIEWPORT_MARGIN * 2);
    const maxH = vh - VIEWPORT_MARGIN * 2;

    const menuW = Math.min(menu.offsetWidth || 208, maxW);
    const menuH = Math.min(menu.scrollHeight || 320, maxH);

    // Horizontal: align right edge to trigger right edge, clamped to viewport
    let left = triggerRect.right - menuW;
    if (left < VIEWPORT_MARGIN) left = VIEWPORT_MARGIN;
    if (left + menuW > vw - VIEWPORT_MARGIN) {
      left = Math.max(VIEWPORT_MARGIN, vw - VIEWPORT_MARGIN - menuW);
    }

    // Vertical: open downward if space allows, otherwise flip upward or clamp
    const spaceBelow = vh - triggerRect.bottom - VIEWPORT_MARGIN;
    const spaceAbove = triggerRect.top - VIEWPORT_MARGIN;
    let top: number;

    if (spaceBelow >= menuH + 6 || spaceBelow >= spaceAbove) {
      top = Math.min(triggerRect.bottom + 6, vh - VIEWPORT_MARGIN - menuH);
    } else {
      top = Math.max(VIEWPORT_MARGIN, triggerRect.top - 6 - menuH);
    }
    top = Math.max(VIEWPORT_MARGIN, top);

    setMenuStyle({
      position: 'fixed',
      top,
      left,
      width: menuW,
      maxHeight: maxH,
      visibility: 'visible',
    });
  }, []);

  useLayoutEffect(() => {
    if (!open) return;
    reposition();
  }, [open, showPlaylists, playlists.length, reposition]);

  useEffect(() => {
    if (!open) return;

    const onOutside = (e: MouseEvent | PointerEvent) => {
      const target = e.target as Node;
      if (
        !triggerRef.current?.contains(target) &&
        !menuRef.current?.contains(target)
      ) {
        setOpen(false);
        setShowPlaylists(false);
      }
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setOpen(false);
        setShowPlaylists(false);
      }
    };
    const onViewportChange = () => reposition();

    document.addEventListener('pointerdown', onOutside);
    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('resize', onViewportChange);
    window.addEventListener('scroll', onViewportChange, true);
    return () => {
      document.removeEventListener('pointerdown', onOutside);
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('resize', onViewportChange);
      window.removeEventListener('scroll', onViewportChange, true);
    };
  }, [open, reposition]);

  const close = () => {
    setOpen(false);
    setShowPlaylists(false);
  };

  return (
    <div className="relative shrink-0" onClick={(e) => e.stopPropagation()}>
      <button
        ref={triggerRef}
        type="button"
        aria-label="More options"
        aria-haspopup="menu"
        aria-expanded={open}
        onClick={() => {
          setOpen((v) => !v);
          setShowPlaylists(false);
        }}
        className="flex h-9 w-9 items-center justify-center rounded-full text-on-surface-variant transition-colors hover:bg-surface-high hover:text-on-surface cursor-pointer"
      >
        <MoreVertical className="h-4 w-4" />
      </button>

      {open &&
        createPortal(
          <div
            ref={menuRef}
            role="menu"
            style={menuStyle}
            onClick={(e) => e.stopPropagation()}
            className="animate-kinetik-scale z-[70] overflow-y-auto rounded-2xl bg-surface-high p-1.5 shadow-dock ring-1 ring-white/10"
          >
            <button
              type="button"
              role="menuitem"
              onClick={() => {
                close();
                onPlay();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <Play className="h-4 w-4 shrink-0 text-accent" />
              <span className="truncate">Play</span>
            </button>
            <button
              type="button"
              role="menuitem"
              onClick={() => {
                close();
                onAddToQueue();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <ListEnd className="h-4 w-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">Add to play queue</span>
            </button>
            <button
              type="button"
              role="menuitem"
              onClick={() => {
                close();
                onMarkPlayed();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <CheckCircle2 className="h-4 w-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">Mark as played</span>
            </button>
            <button
              type="button"
              role="menuitem"
              onClick={() => {
                close();
                onMarkUnplayed();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <Circle className="h-4 w-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">Mark as not played</span>
            </button>
            <div className="my-1 h-px bg-outline-variant/30" />
            <button
              type="button"
              role="menuitem"
              onClick={() => {
                close();
                onRename();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <Pencil className="h-4 w-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">Rename</span>
            </button>
            <button
              type="button"
              role="menuitem"
              onClick={() => setShowPlaylists((v) => !v)}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <ListPlus className="h-4 w-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">Add to playlist</span>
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
                        close();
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
              role="menuitem"
              onClick={() => {
                close();
                onInfo();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <Info className="h-4 w-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">Info</span>
            </button>
            <button
              type="button"
              role="menuitem"
              onClick={() => {
                close();
                onShare();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <Share2 className="h-4 w-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">Share</span>
            </button>
            <div className="my-1 h-px bg-outline-variant/30" />
            <button
              type="button"
              role="menuitem"
              onClick={() => {
                close();
                onDelete();
              }}
              className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-sm text-error hover:bg-error-container/40 cursor-pointer"
            >
              <Trash2 className="h-4 w-4 shrink-0" />
              <span className="truncate">Delete</span>
            </button>
          </div>,
          document.body
        )}
    </div>
  );
}
