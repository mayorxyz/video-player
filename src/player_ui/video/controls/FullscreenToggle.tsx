import { Maximize2, Minimize2 } from 'lucide-react';

interface FullscreenToggleProps {
  isFullscreen: boolean;
  onToggle: () => void;
  className?: string;
}

export function FullscreenToggle({
  isFullscreen,
  onToggle,
  className = '',
}: FullscreenToggleProps) {
  return (
    <button
      type="button"
      aria-label="Toggle fullscreen"
      onClick={onToggle}
      className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-[#222428]/85 text-on-surface ring-1 ring-[#32343A]/80 backdrop-blur-sm transition-colors hover:bg-[#2B2E33] cursor-pointer sm:h-8 sm:w-8 ${className}`}
    >
      {isFullscreen ? (
        <Minimize2 className="h-3.5 w-3.5" />
      ) : (
        <Maximize2 className="h-3.5 w-3.5" />
      )}
    </button>
  );
}
