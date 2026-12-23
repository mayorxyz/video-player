import type { AspectRatioMode } from '../../../core/types/media';

interface AspectRatioToggleProps {
  mode: AspectRatioMode;
  onCycle: () => void;
  className?: string;
}

export function AspectRatioToggle({
  mode,
  onCycle,
  className = '',
}: AspectRatioToggleProps) {
  return (
    <button
      type="button"
      aria-label={`Aspect ratio: ${mode.toUpperCase()}`}
      title="Cycle aspect ratio"
      onClick={onCycle}
      className={`inline-flex h-7 min-w-[38px] shrink-0 items-center justify-center rounded-full bg-[#222428]/85 px-2 font-mono text-[10px] font-semibold uppercase tracking-wide text-on-surface ring-1 ring-[#32343A]/80 backdrop-blur-sm transition-colors hover:bg-[#2B2E33] cursor-pointer sm:h-8 sm:min-w-[44px] sm:px-2.5 sm:text-[11px] ${className}`}
    >
      {mode.toUpperCase()}
    </button>
  );
}
