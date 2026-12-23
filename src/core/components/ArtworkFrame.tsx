import { useState } from 'react';
import { Film, Music } from 'lucide-react';
import type { MediaKind } from '../types/media';

interface ArtworkFrameProps {
  src?: string;
  alt: string;
  kind: MediaKind;
  aspectClass?: string;
  roundedClass?: string;
  progress?: number; // 0 to 1
  className?: string;
  children?: React.ReactNode;
}

export function ArtworkFrame({
  src,
  alt,
  kind,
  aspectClass = 'aspect-video',
  roundedClass = 'rounded-2xl',
  progress,
  className = '',
  children,
}: ArtworkFrameProps) {
  const [failed, setFailed] = useState(false);

  return (
    <div
      className={`relative overflow-hidden bg-surface-container select-none ${aspectClass} ${roundedClass} ${className}`}
    >
      {src && !failed ? (
        <img
          src={src}
          alt={alt}
          referrerPolicy="no-referrer"
          loading="lazy"
          onError={() => setFailed(true)}
          className="h-full w-full object-cover transition-transform duration-300 ease-out group-hover:scale-[1.02]"
        />
      ) : (
        <div className="flex h-full w-full items-center justify-center bg-gradient-to-br from-surface-high via-surface-container to-surface-lowest">
          {kind === 'video' ? (
            <Film className="h-8 w-8 text-outline" strokeWidth={1.5} />
          ) : (
            <Music className="h-8 w-8 text-outline" strokeWidth={1.5} />
          )}
        </div>
      )}

      {children}

      {typeof progress === 'number' && progress > 0 && progress < 1 && (
        <div className="pointer-events-none absolute inset-x-0 bottom-0 h-[3px] bg-player-black/60">
          <div
            className="h-full bg-accent transition-transform duration-200 origin-left"
            style={{ transform: `scaleX(${Math.max(0.02, Math.min(1, progress))})` }}
          />
        </div>
      )}
    </div>
  );
}
