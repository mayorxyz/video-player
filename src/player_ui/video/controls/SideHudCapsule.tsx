import { useRef, useState } from 'react';
import { Sun, Volume2, VolumeX } from 'lucide-react';
import { clamp } from '../../../core/utils/format';

interface SideHudCapsuleProps {
  kind: 'volume' | 'brightness';
  value: number; // volume: 0..1, brightness: 0.3..1.35 (normalized via min/max)
  min?: number;
  max?: number;
  muted?: boolean;
  visible: boolean;
  onChange: (value: number) => void;
  onInteractStart?: () => void;
  side: 'left' | 'right';
}

export function SideHudCapsule({
  kind,
  value,
  min = 0,
  max = 1,
  muted = false,
  visible,
  onChange,
  onInteractStart,
  side,
}: SideHudCapsuleProps) {
  const trackRef = useRef<HTMLDivElement>(null);
  const [dragging, setDragging] = useState(false);

  const effectiveVal = kind === 'volume' && muted ? 0 : clamp(value, min, max);
  const ratio = (effectiveVal - min) / (max - min || 1);
  const pct = clamp(ratio * 100, 0, 100);

  const updateFromClientY = (clientY: number) => {
    const rect = trackRef.current?.getBoundingClientRect();
    if (!rect || rect.height <= 0) return;
    const fromBottom = clamp(1 - (clientY - rect.top) / rect.height, 0, 1);
    onChange(min + fromBottom * (max - min));
  };

  const displayPercent = Math.round(effectiveVal * 100);
  const isBoosted = kind === 'volume' && !muted && effectiveVal > 1.005;
  const unityPct = kind === 'volume' && max > 1 ? ((1 - min) / (max - min)) * 100 : null;

  return (
    <div
      className={`fixed top-1/2 z-30 -translate-y-1/2 flex flex-col items-center gap-1.5 transition-opacity duration-200 select-none [@media(max-height:440px)]:top-[44%] ${
        side === 'left' ? 'left-3 md:left-4' : 'right-3 md:right-4'
      } ${visible || dragging ? 'opacity-100' : 'opacity-[0.06] hover:opacity-70'}`}
    >
      {/* Tiny percentage label only clearly visible when active */}
      <span
        className={`font-mono text-[10px] font-semibold drop-shadow-[0_1px_4px_rgba(0,0,0,0.9)] tabular-nums ${
          isBoosted ? 'text-[#FF8A4C]' : 'text-on-surface'
        }`}
      >
        {displayPercent}%
      </span>

      {/* Ultra-slim vertical dotted capsule */}
      <div
        ref={trackRef}
        role="slider"
        tabIndex={0}
        aria-label={kind === 'volume' ? 'Volume slider' : 'Brightness slider'}
        aria-valuemin={Math.round(min * 100)}
        aria-valuemax={Math.round(max * 100)}
        aria-valuenow={displayPercent}
        onPointerDown={(e) => {
          e.stopPropagation();
          e.currentTarget.setPointerCapture(e.pointerId);
          setDragging(true);
          onInteractStart?.();
          updateFromClientY(e.clientY);
        }}
        onPointerMove={(e) => {
          if (!dragging) return;
          e.stopPropagation();
          onInteractStart?.();
          updateFromClientY(e.clientY);
        }}
        onPointerUp={(e) => {
          if (!dragging) return;
          e.stopPropagation();
          setDragging(false);
          e.currentTarget.releasePointerCapture(e.pointerId);
        }}
        onClick={(e) => e.stopPropagation()}
        className="relative h-28 w-4 cursor-pointer overflow-hidden rounded-full bg-[#1C1E20]/80 ring-1 ring-[#35383E]/80 backdrop-blur-sm md:h-32 md:w-[18px] [@media(max-height:440px)]:h-24 [@media(max-height:360px)]:h-20"
      >
        {/* Active vertical fill from bottom */}
        <div
          className="absolute inset-x-0 bottom-0 transition-[height,background-color] duration-75 ease-out"
          style={{
            height: `${pct}%`,
            background:
              kind === 'volume'
                ? isBoosted
                  ? 'linear-gradient(to top, #F95D1E 0%, #F95D1E 50%, #FF3B30 100%)'
                  : '#F95D1E'
                : '#F2EFE9',
            opacity: 0.9,
          }}
        />

        {/* Subtle 100% unity marker for VLC-style 200% boost */}
        {unityPct !== null && (
          <div
            className="pointer-events-none absolute inset-x-0 h-[1.5px] bg-white/55"
            style={{ bottom: `${unityPct}%` }}
          />
        )}

        {/* Subtle vertical hardware dots */}
        <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-between py-2.5">
          {Array.from({ length: 7 }).map((_, idx) => {
            const dotRatio = (6 - idx) / 6;
            const active = dotRatio <= ratio;
            return (
              <span
                key={idx}
                className={`h-[2.5px] w-[2.5px] rounded-full ${
                  active ? 'bg-[#141518]/70' : 'bg-[#8D9096]/60'
                }`}
              />
            );
          })}
        </div>

        {/* Crisp horizontal thumb bar */}
        <div
          className="pointer-events-none absolute left-1/2 h-[3px] w-2.5 -translate-x-1/2 translate-y-1/2 rounded-full bg-[#F5F4F1] shadow"
          style={{ bottom: `clamp(5px, ${pct}%, calc(100% - 5px))` }}
        />
      </div>

      {/* Tiny icon */}
      <span
        className={`drop-shadow-[0_1px_4px_rgba(0,0,0,0.9)] ${
          isBoosted ? 'text-[#FF8A4C]' : 'text-on-surface'
        }`}
      >
        {kind === 'brightness' ? (
          <Sun className="h-3.5 w-3.5" />
        ) : muted || effectiveVal === 0 ? (
          <VolumeX className="h-3.5 w-3.5" />
        ) : (
          <Volume2 className="h-3.5 w-3.5" />
        )}
      </span>
    </div>
  );
}
