import { useEffect, useRef, useState } from 'react';

const DEFAULT_SPEEDS = [0.5, 1, 1.25, 1.5, 2];

interface SpeedSelectorProps {
  speed: number;
  options?: number[];
  onChange: (speed: number) => void;
  className?: string;
}

export function SpeedSelector({
  speed,
  options = DEFAULT_SPEEDS,
  onChange,
  className = '',
}: SpeedSelectorProps) {
  const [expanded, setExpanded] = useState(false);
  const containerRef = useRef<HTMLDivElement>(null);
  const fallbackTimerRef = useRef<number | null>(null);

  const scheduleFallback = () => {
    if (fallbackTimerRef.current) window.clearTimeout(fallbackTimerRef.current);
    fallbackTimerRef.current = window.setTimeout(() => {
      setExpanded(false);
    }, 3000);
  };

  useEffect(() => {
    if (!expanded) {
      if (fallbackTimerRef.current) window.clearTimeout(fallbackTimerRef.current);
      return;
    }
    scheduleFallback();

    const handleOutside = (e: MouseEvent | TouchEvent) => {
      if (
        containerRef.current &&
        !containerRef.current.contains(e.target as Node)
      ) {
        setExpanded(false);
      }
    };

    document.addEventListener('mousedown', handleOutside);
    document.addEventListener('touchstart', handleOutside);
    return () => {
      if (fallbackTimerRef.current) window.clearTimeout(fallbackTimerRef.current);
      document.removeEventListener('mousedown', handleOutside);
      document.removeEventListener('touchstart', handleOutside);
    };
  }, [expanded]);

  const handleSelect = (rate: number) => {
    onChange(rate);
    // Briefly show selection, then collapse back automatically
    if (fallbackTimerRef.current) window.clearTimeout(fallbackTimerRef.current);
    fallbackTimerRef.current = window.setTimeout(() => {
      setExpanded(false);
    }, 450);
  };

  return (
    <div ref={containerRef} className={`relative z-20 ${className}`}>
      {/* Compact trigger button (always keeps bar uncluttered & centered) */}
      <button
        type="button"
        aria-label="Playback speed"
        aria-expanded={expanded}
        onClick={() => setExpanded((v) => !v)}
        className={`inline-flex h-7 min-w-[38px] items-center justify-center rounded-full px-2 font-mono text-[11px] font-semibold ring-1 backdrop-blur-sm transition-colors duration-100 cursor-pointer tabular-nums sm:h-8 sm:min-w-[44px] sm:px-2.5 ${
          expanded
            ? 'bg-accent text-[#1D0400] ring-accent'
            : 'bg-[#1B1D20]/85 text-accent ring-[#2B2D32]/80 hover:bg-[#26292D]'
        }`}
      >
        {speed}x
      </button>

      {/* Expanded speed picker tray — floats above so center controls never shift */}
      {expanded && (
        <div
          role="menu"
          aria-label="Speed options"
          onMouseMove={scheduleFallback}
          className="animate-kinetik-scale no-scrollbar absolute bottom-full left-0 mb-2 flex max-w-[calc(100vw-24px)] items-center gap-0.5 overflow-x-auto rounded-full bg-[#1B1D20]/90 p-0.5 ring-1 ring-[#32353B] backdrop-blur-md shadow-dock"
        >
          {options.map((rate) => {
            const active = speed === rate;
            return (
              <button
                key={rate}
                type="button"
                role="menuitem"
                onClick={() => handleSelect(rate)}
                className={`rounded-full px-2.5 py-1 font-mono text-[11px] font-semibold transition-colors duration-100 cursor-pointer tabular-nums whitespace-nowrap ${
                  active
                    ? 'bg-accent text-[#1D0400]'
                    : 'text-[#C7C6CB] hover:bg-[#2A2D32] hover:text-on-surface'
                }`}
              >
                {rate}x
              </button>
            );
          })}
        </div>
      )}
    </div>
  );
}
