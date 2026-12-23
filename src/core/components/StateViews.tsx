import { AlertTriangle, FolderLock, FolderOpen, Loader2 } from 'lucide-react';

interface EmptyStateProps {
  title: string;
  description: string;
  actionLabel?: string;
  onAction?: () => void;
  secondaryLabel?: string;
  onSecondary?: () => void;
}

export function LoadingState({ label = 'Scanning library...' }: { label?: string }) {
  return (
    <div className="flex flex-col items-center justify-center gap-3 py-20 text-center">
      <Loader2 className="h-7 w-7 animate-spin text-accent" strokeWidth={2} />
      <p className="text-sm font-medium text-on-surface-variant">{label}</p>
    </div>
  );
}

export function EmptyState({
  title,
  description,
  actionLabel,
  onAction,
  secondaryLabel,
  onSecondary,
}: EmptyStateProps) {
  return (
    <div className="flex flex-col items-center justify-center rounded-3xl bg-surface-low px-6 py-16 text-center">
      <div className="mb-4 flex h-12 w-12 items-center justify-center rounded-2xl bg-surface-high text-on-surface-variant">
        <FolderOpen className="h-6 w-6" strokeWidth={1.6} />
      </div>
      <h3 className="font-display text-lg font-bold text-on-surface">{title}</h3>
      <p className="mt-1.5 max-w-sm text-sm text-on-surface-variant">{description}</p>
      {(actionLabel || secondaryLabel) && (
        <div className="mt-6 flex flex-wrap items-center justify-center gap-3">
          {actionLabel && onAction && (
            <button
              type="button"
              onClick={onAction}
              className="rounded-full bg-accent px-5 py-2.5 text-sm font-semibold text-accent-on-container transition-colors duration-100 hover:bg-accent-hover cursor-pointer whitespace-nowrap shrink-0"
            >
              {actionLabel}
            </button>
          )}
          {secondaryLabel && onSecondary && (
            <button
              type="button"
              onClick={onSecondary}
              className="rounded-full bg-surface-high px-5 py-2.5 text-sm font-semibold text-on-surface transition-colors duration-100 hover:bg-surface-highest cursor-pointer whitespace-nowrap shrink-0"
            >
              {secondaryLabel}
            </button>
          )}
        </div>
      )}
    </div>
  );
}

export function PermissionDeniedState({
  onRequestAgain,
  onUseFallback,
}: {
  onRequestAgain: () => void;
  onUseFallback?: () => void;
}) {
  return (
    <div className="flex flex-col items-center justify-center rounded-3xl bg-surface-low px-6 py-16 text-center">
      <div className="mb-4 flex h-12 w-12 items-center justify-center rounded-2xl bg-error-container text-on-error-container">
        <FolderLock className="h-6 w-6" strokeWidth={1.6} />
      </div>
      <h3 className="font-display text-lg font-bold text-on-surface">Storage access denied</h3>
      <p className="mt-1.5 max-w-md text-sm text-on-surface-variant">
        Kinetik Player needs folder read permission to scan and index local videos and audio files.
        No media leaves your device.
      </p>
      <div className="mt-6 flex flex-wrap items-center justify-center gap-3">
        <button
          type="button"
          onClick={onRequestAgain}
          className="rounded-full bg-accent px-5 py-2.5 text-sm font-semibold text-accent-on-container transition-colors duration-100 hover:bg-accent-hover cursor-pointer whitespace-nowrap shrink-0"
        >
          Allow folder access
        </button>
        {onUseFallback && (
          <button
            type="button"
            onClick={onUseFallback}
            className="rounded-full bg-surface-high px-5 py-2.5 text-sm font-semibold text-on-surface transition-colors duration-100 hover:bg-surface-highest cursor-pointer whitespace-nowrap shrink-0"
          >
            Choose files instead
          </button>
        )}
      </div>
    </div>
  );
}

export function ErrorState({
  title = 'Unable to play file',
  description = 'This media format or stream URL could not be decoded by the player.',
  onAction,
  actionLabel = 'Close',
}: {
  title?: string;
  description?: string;
  onAction?: () => void;
  actionLabel?: string;
}) {
  return (
    <div className="flex flex-col items-center justify-center px-6 py-12 text-center">
      <div className="mb-4 flex h-12 w-12 items-center justify-center rounded-2xl bg-error-container text-on-error-container">
        <AlertTriangle className="h-6 w-6" strokeWidth={1.6} />
      </div>
      <h3 className="font-display text-lg font-bold text-on-surface">{title}</h3>
      <p className="mt-1.5 max-w-md text-sm text-on-surface-variant">{description}</p>
      {onAction && (
        <button
          type="button"
          onClick={onAction}
          className="mt-6 rounded-full bg-surface-high px-5 py-2.5 text-sm font-semibold text-on-surface transition-colors duration-100 hover:bg-surface-highest cursor-pointer whitespace-nowrap shrink-0"
        >
          {actionLabel}
        </button>
      )}
    </div>
  );
}
