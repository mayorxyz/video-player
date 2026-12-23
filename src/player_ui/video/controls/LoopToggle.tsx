import { Repeat, Repeat1 } from 'lucide-react';
import type { LoopMode } from '../../../core/types/media';

interface LoopToggleProps {
  mode: LoopMode;
  onCycle: () => void;
  className?: string;
}

export function LoopToggle({ mode, onCycle, className = '' }: LoopToggleProps) {
  return (
    <button
      type="button"
      aria-label="Cycle loop mode"
      onClick={onCycle}
      className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-[#222428]/85 ring-1 ring-[#32343A]/80 backdrop-blur-sm transition-colors hover:bg-[#2B2E33] cursor-pointer sm:h-8 sm:w-8 ${
        mode !== 'off' ? 'text-accent' : 'text-on-surface'
      } ${className}`}
    >
      {mode === 'one' ? (
        <Repeat1 className="h-3.5 w-3.5" />
      ) : (
        <Repeat className="h-3.5 w-3.5" />
      )}
    </button>
  );
}
