import { useEffect, useRef, useState } from 'react';
import {
  ChevronDown,
  ListMusic,
  Pause,
  Play,
  Repeat,
  Repeat1,
  Shuffle,
  SkipBack,
  SkipForward,
  X,
} from 'lucide-react';
import type { LoopMode, MediaItem } from '../../core/types/media';
import { clamp, formatTime, formatTimeHMS } from '../../core/utils/format';
import { ArtworkFrame } from '../../core/components/ArtworkFrame';
import { audioEngine } from '../../services/audioEngine';
import { DottedTimelineScrubber } from '../../core/components/DottedCapsuleControls';

interface MiniAudioPlayerProps {
  item: MediaItem;
  isPlaying: boolean;
  currentTime: number;
  duration: number;
  onTogglePlay: () => void;
  onNext: () => void;
  onExpand: () => void;
  onClose: () => void;
}

export function MiniAudioPlayer({
  item,
  isPlaying,
  currentTime,
  duration,
  onTogglePlay,
  onNext,
  onExpand,
  onClose,
}: MiniAudioPlayerProps) {
  const progress = duration > 0 ? clamp(currentTime / duration, 0, 1) : 0;

  return (
    <div
      role="region"
      aria-label="Now playing mini player"
      className="relative overflow-hidden rounded-2xl bg-obsidian/95 shadow-dock backdrop-blur-md border border-outline-variant/25"
    >
      <div className="flex items-center gap-2.5 px-2.5 py-2 sm:gap-3 sm:px-3 sm:py-2.5 [@media(max-height:460px)]:py-1.5">
        <button
          type="button"
          onClick={onExpand}
          className="flex min-w-0 flex-1 items-center gap-2.5 sm:gap-3 text-left cursor-pointer"
        >
          <div className="h-10 w-10 shrink-0 [@media(max-height:460px)]:h-9 [@media(max-height:460px)]:w-9 sm:h-11 sm:w-11">
            <ArtworkFrame
              src={item.thumbnailUrl}
              alt={item.title}
              kind="audio"
              aspectClass="aspect-square"
              roundedClass="rounded-xl"
            />
          </div>
          <div className="min-w-0 flex-1">
            <p className="truncate text-sm font-semibold text-on-surface">
              {item.title}
            </p>
            <p className="truncate text-xs text-on-surface-variant">
              {item.artist || 'Unknown artist'}
            </p>
          </div>
        </button>

        <div className="flex items-center gap-1 shrink-0">
          <button
            type="button"
            aria-label={isPlaying ? 'Pause' : 'Play'}
            onClick={onTogglePlay}
            className="flex h-9 w-9 items-center justify-center rounded-full bg-accent text-accent-on-container transition-colors hover:bg-accent-hover cursor-pointer sm:h-10 sm:w-10 [@media(max-height:460px)]:h-8 [@media(max-height:460px)]:w-8"
          >
            {isPlaying ? (
              <Pause className="h-4 w-4 fill-current" />
            ) : (
              <Play className="h-4 w-4 fill-current ml-0.5" />
            )}
          </button>
          <button
            type="button"
            aria-label="Next track"
            onClick={onNext}
            className="flex h-8 w-8 items-center justify-center rounded-full text-on-surface hover:bg-surface-high cursor-pointer sm:h-9 sm:w-9"
          >
            <SkipForward className="h-4 w-4" />
          </button>
          <button
            type="button"
            aria-label="Close mini player"
            onClick={onClose}
            className="flex h-8 w-8 items-center justify-center rounded-full text-outline hover:bg-surface-high hover:text-on-surface cursor-pointer sm:h-9 sm:w-9"
          >
            <X className="h-4 w-4" />
          </button>
        </div>
      </div>

      {/* Bottom hairline progress bar */}
      <div className="h-[2px] w-full bg-surface-highest">
        <div
          className="h-full bg-accent origin-left transition-transform duration-150"
          style={{ transform: `scaleX(${progress})` }}
        />
      </div>
    </div>
  );
}

interface FullAudioPlayerProps {
  item: MediaItem;
  queue: MediaItem[];
  isPlaying: boolean;
  currentTime: number;
  duration: number;
  shuffle: boolean;
  loopMode: LoopMode;
  onTogglePlay: () => void;
  onSeek: (time: number) => void;
  onPrev: () => void;
  onNext: () => void;
  onToggleShuffle: () => void;
  onCycleLoop: () => void;
  onSelectTrack: (item: MediaItem) => void;
  onCollapse: () => void;
}

export function FullAudioPlayer({
  item,
  queue,
  isPlaying,
  currentTime,
  duration,
  shuffle,
  loopMode,
  onTogglePlay,
  onSeek,
  onPrev,
  onNext,
  onToggleShuffle,
  onCycleLoop,
  onSelectTrack,
  onCollapse,
}: FullAudioPlayerProps) {
  const [showQueue, setShowQueue] = useState(false);
  const canvasRef = useRef<HTMLCanvasElement>(null);

  // Subtle live Web Audio spectrum bars
  useEffect(() => {
    let raf = 0;
    const render = () => {
      const canvas = canvasRef.current;
      if (canvas) {
        const ctx = canvas.getContext('2d');
        if (ctx) {
          const w = canvas.width;
          const h = canvas.height;
          ctx.clearRect(0, 0, w, h);
          const data = audioEngine.getFrequencyData();
          const bars = 28;
          const gap = 4;
          const barW = (w - gap * (bars - 1)) / bars;

          for (let i = 0; i < bars; i++) {
            const raw = data && isPlaying ? data[i % data.length] / 255 : 0.08;
            const barH = Math.max(3, raw * h * 0.85);
            const x = i * (barW + gap);
            const y = (h - barH) / 2;
            ctx.fillStyle = i % 3 === 0 && isPlaying ? '#F95D1E' : 'rgba(226,226,227,0.32)';
            ctx.beginPath();
            ctx.roundRect(x, y, barW, barH, 3);
            ctx.fill();
          }
        }
      }
      raf = window.requestAnimationFrame(render);
    };
    raf = window.requestAnimationFrame(render);
    return () => window.cancelAnimationFrame(raf);
  }, [isPlaying]);

  return (
    <div className="fixed inset-0 z-50 flex flex-col overflow-hidden bg-surface-lowest text-on-surface animate-kinetik-enter">
      {/* Subtle atmospheric cover backdrop */}
      {item.thumbnailUrl && (
        <div className="pointer-events-none absolute inset-0 overflow-hidden">
          <img
            src={item.thumbnailUrl}
            alt=""
            aria-hidden="true"
            className="h-full w-full scale-125 object-cover opacity-20 blur-3xl"
          />
          <div className="absolute inset-0 bg-gradient-to-b from-surface-lowest/70 via-surface-lowest/85 to-surface-lowest" />
        </div>
      )}

      {/* Top header */}
      <header className="relative z-10 flex shrink-0 items-center justify-between px-4 py-3 md:px-8 md:py-4 [@media(max-height:520px)]:py-2">
        <button
          type="button"
          aria-label="Minimise player"
          onClick={onCollapse}
          className="flex h-9 w-9 items-center justify-center rounded-full text-on-surface hover:bg-surface-high/60 cursor-pointer sm:h-10 sm:w-10"
        >
          <ChevronDown className="h-5 w-5 sm:h-6 sm:w-6" />
        </button>
        <div className="min-w-0 px-2 text-center">
          <p className="text-xs font-semibold text-on-surface-variant">
            Now playing
          </p>
          <p className="truncate text-xs text-outline">{item.album || item.folder}</p>
        </div>
        <button
          type="button"
          aria-label="Toggle queue"
          onClick={() => setShowQueue((v) => !v)}
          className={`flex h-9 w-9 items-center justify-center rounded-full transition-colors cursor-pointer sm:h-10 sm:w-10 ${
            showQueue
              ? 'bg-surface-high text-accent'
              : 'text-on-surface hover:bg-surface-high/60'
          }`}
        >
          <ListMusic className="h-5 w-5" />
        </button>
      </header>

      {/* Main stage — switches to sleek 2-column horizontal layout on landscape phones */}
      <div className="relative z-10 mx-auto flex min-h-0 w-full max-w-4xl flex-1 flex-col items-center justify-center overflow-y-auto px-4 pb-6 pb-safe sm:px-6 sm:pb-10 [@media(max-height:520px)]:overflow-hidden [@media(max-height:520px)]:pb-3">
        {showQueue ? (
          <div className="w-full max-w-lg flex-1 overflow-y-auto py-2 space-y-1">
            <h2 className="mb-3 font-display text-lg font-bold text-on-surface">
              Up next ({queue.length})
            </h2>
            {queue.map((track) => {
              const active = track.id === item.id;
              return (
                <button
                  key={track.id}
                  type="button"
                  onClick={() => onSelectTrack(track)}
                  className={`flex w-full items-center gap-3.5 rounded-2xl p-2.5 text-left transition-colors cursor-pointer ${
                    active ? 'bg-surface-high/80' : 'hover:bg-surface-low/70'
                  }`}
                >
                  <div className="h-11 w-11 shrink-0">
                    <ArtworkFrame
                      src={track.thumbnailUrl}
                      alt={track.title}
                      kind="audio"
                      aspectClass="aspect-square"
                      roundedClass="rounded-xl"
                    />
                  </div>
                  <div className="min-w-0 flex-1">
                    <p
                      className={`truncate text-sm font-semibold ${
                        active ? 'text-accent' : 'text-on-surface'
                      }`}
                    >
                      {track.title}
                    </p>
                    <p className="truncate text-xs text-on-surface-variant">
                      {track.artist || 'Unknown artist'}
                    </p>
                  </div>
                  <span className="font-mono text-xs text-outline tabular-nums">
                    {formatTime(track.duration)}
                  </span>
                </button>
              );
            })}
          </div>
        ) : (
          <div className="flex w-full max-w-md flex-col items-center [@media(max-height:520px)]:max-w-3xl [@media(max-height:520px)]:flex-row [@media(max-height:520px)]:items-center [@media(max-height:520px)]:justify-center [@media(max-height:520px)]:gap-7">
            {/* Album artwork */}
            <div className="w-full max-w-[260px] shrink-0 sm:max-w-[320px] shadow-dock rounded-3xl [@media(max-height:520px)]:w-[165px] [@media(max-height:520px)]:max-w-[165px] [@media(max-height:380px)]:w-[136px] [@media(max-height:380px)]:max-w-[136px]">
              <ArtworkFrame
                src={item.thumbnailUrl}
                alt={item.title}
                kind="audio"
                aspectClass="aspect-square"
                roundedClass="rounded-3xl"
              />
            </div>

            {/* Metadata + visualizer + scrubber + controls */}
            <div className="flex w-full min-w-0 flex-col items-center [@media(max-height:520px)]:flex-1 [@media(max-height:520px)]:items-stretch">
              <div className="mt-6 w-full text-center [@media(max-height:520px)]:mt-0 [@media(max-height:520px)]:text-left">
                <h1 className="truncate font-display text-xl font-bold text-on-surface sm:text-2xl [@media(max-height:520px)]:text-xl">
                  {item.title}
                </h1>
                <p className="mt-1 truncate text-xs text-on-surface-variant sm:text-sm">
                  {item.artist || 'Unknown artist'}
                  {item.codec ? ` · ${item.codec}` : ''}
                  {item.sampleRateHz
                    ? ` · ${(item.sampleRateHz / 1000).toFixed(item.sampleRateHz % 1000 === 0 ? 0 : 1)} kHz`
                    : ''}
                </p>
              </div>

              {/* Subtle real-time frequency visualizer */}
              <canvas
                ref={canvasRef}
                width={280}
                height={36}
                className="mt-4 h-8 w-full max-w-[280px] opacity-85 sm:mt-5 sm:h-9 [@media(max-height:520px)]:mt-3 [@media(max-height:520px)]:h-6 [@media(max-height:520px)]:max-w-full [@media(max-height:360px)]:hidden"
              />

              {/* Timeline scrubber */}
              <div className="mt-5 w-full sm:mt-6 [@media(max-height:520px)]:mt-3">
                <div className="flex items-center gap-2.5 sm:gap-3">
                  <span className="shrink-0 font-mono text-[11px] font-semibold text-on-surface tabular-nums sm:text-xs">
                    {formatTimeHMS(currentTime)}
                  </span>
                  <DottedTimelineScrubber
                    value={currentTime}
                    max={duration}
                    onChange={onSeek}
                    dotCount={10}
                  />
                  <span className="shrink-0 font-mono text-[11px] text-outline tabular-nums sm:text-xs">
                    {formatTimeHMS(duration)}
                  </span>
                </div>
              </div>

              {/* Primary controls */}
              <div className="mt-5 flex w-full items-center justify-between gap-1.5 sm:mt-6 sm:gap-2 [@media(max-height:520px)]:mt-3">
                <button
                  type="button"
                  aria-label="Toggle shuffle"
                  onClick={onToggleShuffle}
                  className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-[#222428] ring-1 ring-[#32343A] cursor-pointer sm:h-10 sm:w-10 ${
                    shuffle ? 'text-accent' : 'text-on-surface-variant hover:text-on-surface'
                  }`}
                >
                  <Shuffle className="h-4 w-4" />
                </button>
                <button
                  type="button"
                  aria-label="Previous track"
                  onClick={onPrev}
                  className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-[#222428] text-on-surface ring-1 ring-[#32343A] hover:bg-[#2B2E33] cursor-pointer sm:h-11 sm:w-11"
                >
                  <SkipBack className="h-4 w-4" />
                </button>
                <button
                  type="button"
                  aria-label={isPlaying ? 'Pause' : 'Play'}
                  onClick={onTogglePlay}
                  className="inline-flex h-11 min-w-[104px] shrink-0 items-center justify-center gap-2 rounded-full bg-[#F2EFE9] px-5 text-sm font-bold text-[#141518] shadow-dock transition-transform duration-100 hover:bg-white active:scale-[0.98] cursor-pointer sm:h-12 sm:min-w-[132px] sm:gap-2.5 sm:px-7 [@media(max-height:520px)]:h-10 [@media(max-height:520px)]:min-w-[108px]"
                >
                  {isPlaying ? (
                    <Pause className="h-4 w-4 text-accent" strokeWidth={2.2} />
                  ) : (
                    <Play className="h-4 w-4 text-accent" strokeWidth={2.2} />
                  )}
                  <span>{isPlaying ? 'Pause' : 'Play'}</span>
                </button>
                <button
                  type="button"
                  aria-label="Next track"
                  onClick={onNext}
                  className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-[#222428] text-on-surface ring-1 ring-[#32343A] hover:bg-[#2B2E33] cursor-pointer sm:h-11 sm:w-11"
                >
                  <SkipForward className="h-4 w-4" />
                </button>
                <button
                  type="button"
                  aria-label="Cycle loop mode"
                  onClick={onCycleLoop}
                  className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-[#222428] ring-1 ring-[#32343A] cursor-pointer sm:h-10 sm:w-10 ${
                    loopMode !== 'off'
                      ? 'text-accent'
                      : 'text-on-surface-variant hover:text-on-surface'
                  }`}
                >
                  {loopMode === 'one' ? (
                    <Repeat1 className="h-4 w-4" />
                  ) : (
                    <Repeat className="h-4 w-4" />
                  )}
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
