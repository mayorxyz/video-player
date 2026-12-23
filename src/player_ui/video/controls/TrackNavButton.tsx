import { SkipBack, SkipForward } from 'lucide-react';

interface TrackNavButtonProps {
  direction: 'prev' | 'next';
  onClick: () => void;
  className?: string;
}

export function TrackNavButton({
  direction,
  onClick,
  className = '',
}: TrackNavButtonProps) {
  const isPrev = direction === 'prev';

  return (
    <button
      type="button"
      aria-label={isPrev ? 'Previous video' : 'Next video'}
      onClick={onClick}
      className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-[#222428]/85 text-on-surface ring-1 ring-[#32343A]/80 backdrop-blur-sm transition-colors hover:bg-[#2B2E33] cursor-pointer sm:h-8 sm:w-8 ${className}`}
    >
      {isPrev ? (
        <SkipBack className="h-3.5 w-3.5" />
      ) : (
        <SkipForward className="h-3.5 w-3.5" />
      )}
    </button>
  );
}
