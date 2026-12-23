import { useRef, useState } from 'react';
import { clamp, formatTime } from '../utils/format';

interface DottedTimelineScrubberProps {
  value: number;
  max: number;
  onChange: (value: number) => void;
  dotCount?: number;
  showHoverTime?: boolean;
  className?: string;
}

export function DottedTimelineScrubber({
  value,
  max,
  onChange,
  dotCount = 16,
  showHoverTime = true,
  className = '',
}: DottedTimelineScrubberProps) {
  const trackRef = useRef<HTMLDivElement>(null);
  const [dragging, setDragging] = useState(false);
  const [hoverInfo, setHoverInfo] = useState<{ pct: number; time: number } | null>(
    null
  );

  const safeMax = max > 0 ? max : 1;
  const pct = clamp((value / safeMax) * 100, 0, 100);

  const computeValue = (clientX: number) => {
    const rect = trackRef.current?.getBoundingClientRect();
    if (!rect || rect.width <= 0) return value;
    const ratio = clamp((clientX - rect.left) / rect.width, 0, 1);
    return ratio * safeMax;
  };

  const handlePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    e.currentTarget.setPointerCapture(e.pointerId);
    setDragging(true);
    onChange(computeValue(e.clientX));
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const rect = trackRef.current?.getBoundingClientRect();
    if (rect && rect.width > 0) {
      const ratio = clamp((e.clientX - rect.left) / rect.width, 0, 1);
      setHoverInfo({ pct: ratio * 100, time: ratio * safeMax });
    }
    if (dragging) {
      onChange(computeValue(e.clientX));
    }
  };

  const handlePointerUp = (e: React.PointerEvent<HTMLDivElement>) => {
    if (dragging) {
      setDragging(false);
      e.currentTarget.releasePointerCapture(e.pointerId);
    }
  };

  return (
    <div
      ref={trackRef}
      role="slider"
      tabIndex={0}
      aria-label="Seek timeline"
      aria-valuemin={0}
      aria-valuemax={Math.round(safeMax)}
      aria-valuenow={Math.round(value)}
      onPointerDown={handlePointerDown}
      onPointerMove={handlePointerMove}
      onPointerUp={handlePointerUp}
      onPointerLeave={() => setHoverInfo(null)}
      onKeyDown={(e) => {
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          onChange(clamp(value + 5, 0, safeMax));
        } else if (e.key === 'ArrowLeft') {
          e.preventDefault();
          onChange(clamp(value - 5, 0, safeMax));
        }
      }}
      className={`group relative h-5 w-full cursor-pointer select-none overflow-visible rounded-full bg-[#1F2124]/25 ring-1 ring-white/15 backdrop-blur-[2px] transition-shadow focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent ${className}`}
    >
      {/* Floating hover timestamp preview */}
      {showHoverTime && hoverInfo && max > 0 && (
        <div
          className="pointer-events-none absolute -top-8 z-20 -translate-x-1/2 whitespace-nowrap rounded-md bg-[#111214]/85 px-2 py-0.5 font-mono text-[11px] font-medium text-on-surface ring-1 ring-white/15 tabular-nums"
          style={{ left: `clamp(26px, ${hoverInfo.pct}%, calc(100% - 26px))` }}
        >
          {formatTime(hoverInfo.time)}
        </div>
      )}

      {/* Clipped inner progress & dots */}
      <div className="relative h-full w-full overflow-hidden rounded-full">
        {/* Played fill bar */}
        <div
          className="absolute inset-y-0 left-0 bg-white/20 transition-[width] duration-75 ease-out"
          style={{ width: `${pct}%` }}
        />

        {/* Evenly spaced hardware dots */}
        <div className="pointer-events-none absolute inset-0 flex items-center justify-between px-3">
          {Array.from({ length: dotCount }).map((_, idx) => {
            const dotPct = (idx / Math.max(1, dotCount - 1)) * 100;
            const passed = dotPct <= pct;
            return (
              <span
                key={idx}
                className={`h-[2px] w-[2px] rounded-full transition-colors ${
                  passed ? 'bg-[#EAE9E6]/55' : 'bg-[#9A9CA2]/35'
                }`}
              />
            );
          })}
        </div>

        {/* Crisp white vertical bar thumb */}
        <div
          className="pointer-events-none absolute top-1/2 h-3 w-[3px] -translate-y-1/2 -translate-x-1/2 rounded-full bg-[#F5F4F1]/85 shadow-[0_0_6px_rgba(0,0,0,0.35)] transition-transform duration-100 group-hover:scale-y-115"
          style={{ left: `clamp(5px, ${pct}%, calc(100% - 5px))` }}
        />
      </div>
    </div>
  );
}

interface DottedVolumeCapsuleProps {
  value: number; // 0..max
  max?: number;
  muted: boolean;
  onChange: (value: number) => void;
  dotCount?: number;
  className?: string;
}

export function DottedVolumeCapsule({
  value,
  max = 1,
  muted,
  onChange,
  dotCount = 7,
  className = '',
}: DottedVolumeCapsuleProps) {
  const trackRef = useRef<HTMLDivElement>(null);
  const [dragging, setDragging] = useState(false);
  const displayVal = muted ? 0 : clamp(value, 0, max);
  const pct = (displayVal / max) * 100;

  const updateFromClientX = (clientX: number) => {
    const rect = trackRef.current?.getBoundingClientRect();
    if (!rect || rect.width <= 0) return;
    onChange(clamp((clientX - rect.left) / rect.width, 0, 1) * max);
  };

  return (
    <div
      ref={trackRef}
      role="slider"
      tabIndex={0}
      aria-label="Volume"
      aria-valuemin={0}
      aria-valuemax={Math.round(max * 100)}
      aria-valuenow={Math.round(displayVal * 100)}
      onPointerDown={(e) => {
        e.currentTarget.setPointerCapture(e.pointerId);
        setDragging(true);
        updateFromClientX(e.clientX);
      }}
      onPointerMove={(e) => {
        if (dragging) updateFromClientX(e.clientX);
      }}
      onPointerUp={(e) => {
        if (dragging) {
          setDragging(false);
          e.currentTarget.releasePointerCapture(e.pointerId);
        }
      }}
      onKeyDown={(e) => {
        if (e.key === 'ArrowRight' || e.key === 'ArrowUp') {
          e.preventDefault();
          onChange(clamp(displayVal + 0.05, 0, max));
        } else if (e.key === 'ArrowLeft' || e.key === 'ArrowDown') {
          e.preventDefault();
          onChange(clamp(displayVal - 0.05, 0, max));
        }
      }}
      className={`group relative h-7 w-24 cursor-pointer select-none overflow-hidden rounded-[9px] bg-[#26282B] ring-1 ring-[#383A40] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent ${className}`}
    >
      {/* Active fill */}
      <div
        className="absolute inset-y-0 left-0 bg-[#626468] transition-[width] duration-75"
        style={{ width: `${pct}%` }}
      />

      {/* Inner dots */}
      <div className="pointer-events-none absolute inset-0 flex items-center justify-between px-2.5">
        {Array.from({ length: dotCount }).map((_, idx) => {
          const dotPct = (idx / Math.max(1, dotCount - 1)) * 100;
          return (
            <span
              key={idx}
              className={`h-[3px] w-[3px] rounded-full ${
                dotPct <= pct ? 'bg-[#F5F4F1]/90' : 'bg-[#7A7C82]/60'
              }`}
            />
          );
        })}
      </div>

      {/* Vertical white thumb */}
      <div
        className="pointer-events-none absolute top-1/2 h-4 w-[3.5px] -translate-y-1/2 -translate-x-1/2 rounded-full bg-[#F5F4F1] shadow"
        style={{ left: `clamp(5px, ${pct}%, calc(100% - 5px))` }}
      />
    </div>
  );
}
