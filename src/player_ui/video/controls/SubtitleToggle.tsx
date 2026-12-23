import { Captions } from 'lucide-react';

interface SubtitleToggleProps {
  active: boolean;
  onClick: () => void;
  className?: string;
}

export function SubtitleToggle({
  active,
  onClick,
  className = '',
}: SubtitleToggleProps) {
  return (
    <button
      type="button"
      aria-label="Subtitles"
      onClick={onClick}
      className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-[#222428]/85 ring-1 ring-[#32343A]/80 backdrop-blur-sm transition-colors hover:bg-[#2B2E33] cursor-pointer sm:h-8 sm:w-8 ${
        active ? 'text-accent' : 'text-on-surface'
      } ${className}`}
    >
      <Captions className="h-3.5 w-3.5" />
    </button>
  );
}
