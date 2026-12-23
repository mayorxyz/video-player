import { Pause, Play } from 'lucide-react';

interface PlayPausePillProps {
  isPlaying: boolean;
  onToggle: () => void;
  className?: string;
}

export function PlayPausePill({
  isPlaying,
  onToggle,
  className = '',
}: PlayPausePillProps) {
  return (
    <button
      type="button"
      aria-label={isPlaying ? 'Pause' : 'Play'}
      onClick={onToggle}
      className={`inline-flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-[#F2EFE9]/15 ring-1 ring-white/20 backdrop-blur-sm transition-all duration-100 hover:bg-[#F2EFE9]/25 active:scale-95 cursor-pointer sm:h-9 sm:w-9 ${className}`}
    >
      {isPlaying ? (
        <Pause className="h-3.5 w-3.5 text-accent" strokeWidth={2.2} />
      ) : (
        <Play className="h-3.5 w-3.5 text-accent ml-0.5" strokeWidth={2.2} />
      )}
    </button>
  );
}
