import { useState, useEffect } from 'react';
import { X } from 'lucide-react';
import type { MediaItem } from '../types/media';
import { formatBitrate, formatBytes, formatResolution, formatTime } from '../utils/format';

function ModalBackdrop({
  title,
  onClose,
  children,
}: {
  title: string;
  onClose: () => void;
  children: React.ReactNode;
}) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center overflow-y-auto bg-player-black/75 p-3 backdrop-blur-sm sm:p-4"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label={title}
        className="animate-kinetik-scale my-auto w-full max-w-md max-h-[90dvh] overflow-y-auto rounded-3xl bg-surface-container p-5 shadow-dock sm:p-6"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="mb-4 flex items-center justify-between gap-4">
          <h2 className="min-w-0 break-words font-display text-lg font-bold text-on-surface">{title}</h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close dialog"
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-on-surface-variant transition-colors hover:bg-surface-high hover:text-on-surface cursor-pointer"
          >
            <X className="h-4 w-4" />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}

export function ConfirmDialog({
  title,
  description,
  confirmLabel = 'Delete',
  destructive = true,
  onConfirm,
  onCancel,
}: {
  title: string;
  description: string;
  confirmLabel?: string;
  destructive?: boolean;
  onConfirm: () => void;
  onCancel: () => void;
}) {
  return (
    <ModalBackdrop title={title} onClose={onCancel}>
      <p className="text-sm leading-relaxed text-on-surface-variant">{description}</p>
      <div className="mt-6 flex flex-wrap items-center justify-end gap-3">
        <button
          type="button"
          onClick={onCancel}
          className="rounded-full bg-surface-high px-4 py-2 text-sm font-semibold text-on-surface transition-colors hover:bg-surface-highest cursor-pointer"
        >
          Cancel
        </button>
        <button
          type="button"
          onClick={onConfirm}
          className={`rounded-full px-5 py-2 text-sm font-semibold transition-colors cursor-pointer ${
            destructive
              ? 'bg-error-container text-on-error-container hover:opacity-90'
              : 'bg-accent text-accent-on-container hover:bg-accent-hover'
          }`}
        >
          {confirmLabel}
        </button>
      </div>
    </ModalBackdrop>
  );
}

export function RenameDialog({
  initialValue,
  onSave,
  onCancel,
}: {
  initialValue: string;
  onSave: (value: string) => void;
  onCancel: () => void;
}) {
  const [value, setValue] = useState(initialValue);

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = value.trim();
    if (trimmed) onSave(trimmed);
  };

  return (
    <ModalBackdrop title="Rename item" onClose={onCancel}>
      <form onSubmit={handleSubmit}>
        <label className="block text-xs font-medium text-on-surface-variant mb-2">
          Display title
        </label>
        <input
          type="text"
          value={value}
          onChange={(e) => setValue(e.target.value)}
          autoFocus
          className="w-full rounded-xl bg-surface-low px-4 py-3 text-sm text-on-surface outline-none ring-1 ring-outline-variant/50 focus:ring-accent"
        />
        <div className="mt-6 flex items-center justify-end gap-3">
          <button
            type="button"
            onClick={onCancel}
            className="rounded-full bg-surface-high px-4 py-2 text-sm font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            Cancel
          </button>
          <button
            type="submit"
            className="rounded-full bg-accent px-5 py-2 text-sm font-semibold text-accent-on-container hover:bg-accent-hover cursor-pointer"
          >
            Save
          </button>
        </div>
      </form>
    </ModalBackdrop>
  );
}

export function MediaInfoDialog({
  item,
  onClose,
}: {
  item: MediaItem;
  onClose: () => void;
}) {
  const rows: [string, string][] = [
    ['File name', item.fileName],
    ['Location', item.path],
    ['Duration', formatTime(item.duration)],
    ['File size', formatBytes(item.sizeBytes)],
    ['Source', item.sourceType === 'demo' ? 'Built-in sample' : item.sourceType === 'url' ? 'Network stream' : 'Local file'],
  ];

  if (item.kind === 'video') {
    if (item.width && item.height) {
      rows.push(['Resolution', `${item.width} × ${item.height} (${formatResolution(item.width, item.height)})`]);
    }
    if (item.fps) rows.push(['Frame rate', `${item.fps} fps`]);
    if (item.codec) rows.push(['Video codec', item.codec]);
    if (item.bitrateKbps) rows.push(['Bitrate', formatBitrate(item.bitrateKbps)]);
    rows.push(['Subtitles', item.subtitles?.length ? item.subtitles.map((s) => s.label).join(', ') : 'None']);
  } else {
    if (item.artist) rows.push(['Artist', item.artist]);
    if (item.album) rows.push(['Album', item.album]);
    if (item.year) rows.push(['Year', String(item.year)]);
    if (item.codec) rows.push(['Format', item.codec]);
    if (item.sampleRateHz) rows.push(['Sample rate', `${(item.sampleRateHz / 1000).toFixed(1)} kHz`]);
    if (item.bitrateKbps) rows.push(['Bitrate', formatBitrate(item.bitrateKbps)]);
  }

  return (
    <ModalBackdrop title="Media info" onClose={onClose}>
      <div className="divide-y divide-outline-variant/25">
        {rows.map(([label, val]) => (
          <div key={label} className="flex items-start justify-between gap-4 py-2.5 text-sm">
            <span className="text-on-surface-variant shrink-0">{label}</span>
            <span className="text-right font-mono text-xs text-on-surface break-all tabular-nums">
              {val}
            </span>
          </div>
        ))}
      </div>
      <div className="mt-5 flex justify-end">
        <button
          type="button"
          onClick={onClose}
          className="rounded-full bg-surface-high px-5 py-2 text-sm font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
        >
          Done
        </button>
      </div>
    </ModalBackdrop>
  );
}

export function NetworkUrlDialog({
  onOpenUrl,
  onCancel,
}: {
  onOpenUrl: (url: string, title?: string) => void;
  onCancel: () => void;
}) {
  const [url, setUrl] = useState('');
  const [title, setTitle] = useState('');
  const [error, setError] = useState('');

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const parsed = new URL(url.trim());
      if (!['http:', 'https:'].includes(parsed.protocol)) {
        setError('Enter an HTTP or HTTPS media URL.');
        return;
      }
      onOpenUrl(url.trim(), title.trim() || undefined);
    } catch {
      setError('Enter a valid URL starting with https:// or http://.');
    }
  };

  return (
    <ModalBackdrop title="Open network URL" onClose={onCancel}>
      <form onSubmit={submit} className="space-y-4">
        <div>
          <label className="mb-1.5 block text-xs font-medium text-on-surface-variant">
            Stream or file URL
          </label>
          <input
            type="url"
            value={url}
            onChange={(e) => {
              setUrl(e.target.value);
              setError('');
            }}
            placeholder="https://example.com/video.mp4"
            autoFocus
            className="w-full rounded-xl bg-surface-low px-4 py-3 font-mono text-xs text-on-surface placeholder:text-outline outline-none ring-1 ring-outline-variant/50 focus:ring-accent"
          />
        </div>
        <div>
          <label className="mb-1.5 block text-xs font-medium text-on-surface-variant">
            Title (optional)
          </label>
          <input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="Custom stream title"
            className="w-full rounded-xl bg-surface-low px-4 py-3 text-sm text-on-surface placeholder:text-outline outline-none ring-1 ring-outline-variant/50 focus:ring-accent"
          />
        </div>
        {error && <p className="text-xs font-medium text-error">{error}</p>}
        <div className="flex items-center justify-end gap-3 pt-2">
          <button
            type="button"
            onClick={onCancel}
            className="rounded-full bg-surface-high px-4 py-2 text-sm font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            Cancel
          </button>
          <button
            type="submit"
            className="rounded-full bg-accent px-5 py-2 text-sm font-semibold text-accent-on-container hover:bg-accent-hover cursor-pointer"
          >
            Play stream
          </button>
        </div>
      </form>
    </ModalBackdrop>
  );
}

export function CreatePlaylistDialog({
  onCreate,
  onCancel,
}: {
  onCreate: (name: string, description: string) => void;
  onCancel: () => void;
}) {
  const [name, setName] = useState('');
  const [desc, setDesc] = useState('');

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    onCreate(name.trim(), desc.trim());
  };

  return (
    <ModalBackdrop title="New playlist" onClose={onCancel}>
      <form onSubmit={submit} className="space-y-4">
        <div>
          <label className="mb-1.5 block text-xs font-medium text-on-surface-variant">Name</label>
          <input
            type="text"
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Evening mix"
            autoFocus
            className="w-full rounded-xl bg-surface-low px-4 py-3 text-sm text-on-surface placeholder:text-outline outline-none ring-1 ring-outline-variant/50 focus:ring-accent"
          />
        </div>
        <div>
          <label className="mb-1.5 block text-xs font-medium text-on-surface-variant">
            Description (optional)
          </label>
          <input
            type="text"
            value={desc}
            onChange={(e) => setDesc(e.target.value)}
            placeholder="Short note about this playlist"
            className="w-full rounded-xl bg-surface-low px-4 py-3 text-sm text-on-surface placeholder:text-outline outline-none ring-1 ring-outline-variant/50 focus:ring-accent"
          />
        </div>
        <div className="flex items-center justify-end gap-3 pt-2">
          <button
            type="button"
            onClick={onCancel}
            className="rounded-full bg-surface-high px-4 py-2 text-sm font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
          >
            Cancel
          </button>
          <button
            type="submit"
            disabled={!name.trim()}
            className="rounded-full bg-accent px-5 py-2 text-sm font-semibold text-accent-on-container hover:bg-accent-hover disabled:opacity-40 cursor-pointer"
          >
            Create
          </button>
        </div>
      </form>
    </ModalBackdrop>
  );
}
