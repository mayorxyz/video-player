import { RotateCcw, RotateCw } from 'lucide-react';

interface SkipButtonProps {
  direction: 'back' | 'forward';
  seconds: number;
  onClick: () => void;
  className?: string;
}

export function SkipButton({
  direction,
  seconds,
  onClick,
  className = '',
}: SkipButtonProps) {
  const isBack = direction === 'back';

  return (
    <button
      type="button"
      aria-label={`Skip ${isBack ? 'back' : 'forward'} ${seconds} seconds`}
      onClick={onClick}
      className={`inline-flex h-7 items-center gap-0.5 rounded-full bg-[#222428]/85 px-2 font-mono text-[10px] font-semibold text-on-surface ring-1 ring-[#32343A]/80 backdrop-blur-sm transition-colors hover:bg-[#2B2E33] cursor-pointer tabular-nums whitespace-nowrap sm:h-8 sm:gap-1 sm:px-2.5 sm:text-[11px] ${className}`}
    >
      {isBack ? (
        <>
          <RotateCcw className="h-3 w-3" />
          <span>{seconds}s</span>
        </>
      ) : (
        <>
          <span>{seconds}s</span>
          <RotateCw className="h-3 w-3" />
        </>
      )}
    </button>
  );
}
