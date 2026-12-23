import type { AspectRatioMode, LoopMode } from '../../../core/types/media';
import { TimelineScrubber } from './TimelineScrubber';
import { SpeedSelector } from './SpeedSelector';
import { AspectRatioToggle } from './AspectRatioToggle';
import { TrackNavButton } from './TrackNavButton';
import { PlayPausePill } from './PlayPausePill';
import { LoopToggle } from './LoopToggle';
import { SubtitleToggle } from './SubtitleToggle';
import { FullscreenToggle } from './FullscreenToggle';

interface VideoControlBarProps {
  currentTime: number;
  duration: number;
  speed: number;
  aspectMode: AspectRatioMode;
  isPlaying: boolean;
  loopMode: LoopMode;
  subtitlesActive: boolean;
  isFullscreen: boolean;
  visible: boolean;
  onSeek: (time: number) => void;
  onSpeedChange: (speed: number) => void;
  onCycleAspect: () => void;
  onPrev: () => void;
  onTogglePlay: () => void;
  onNext: () => void;
  onCycleLoop: () => void;
  onToggleSubtitles: () => void;
  onToggleFullscreen: () => void;
}

export function VideoControlBar({
  currentTime,
  duration,
  speed,
  aspectMode,
  isPlaying,
  loopMode,
  subtitlesActive,
  isFullscreen,
  visible,
  onSeek,
  onSpeedChange,
  onCycleAspect,
  onPrev,
  onTogglePlay,
  onNext,
  onCycleLoop,
  onToggleSubtitles,
  onToggleFullscreen,
}: VideoControlBarProps) {
  return (
    <div
      className={`absolute inset-x-0 bottom-0 z-30 flex flex-col gap-2 px-3 pb-3 pb-safe transition-opacity duration-200 sm:gap-2.5 sm:px-5 sm:pb-4 md:px-6 md:pb-5 [@media(max-height:460px)]:gap-1.5 [@media(max-height:460px)]:px-5 [@media(max-height:460px)]:pb-2.5 ${
        visible ? 'opacity-100' : 'opacity-0 pointer-events-none'
      }`}
    >
      {/* Row 1: Scrubber floating directly over the video (no background bar) */}
      <TimelineScrubber
        currentTime={currentTime}
        duration={duration}
        onSeek={onSeek}
      />

      {/* Row 2: Left speed + fit | Centered [Prev] [Play/Pause] [Next] | Right subtitles, loop & fullscreen */}
      <div className="flex min-h-[34px] w-full items-center justify-between gap-1.5 sm:grid sm:min-h-[36px] sm:grid-cols-[1fr_auto_1fr] sm:gap-2">
        <div className="flex shrink-0 items-center justify-start gap-1 sm:gap-1.5">
          <SpeedSelector speed={speed} onChange={onSpeedChange} />
          <AspectRatioToggle mode={aspectMode} onCycle={onCycleAspect} />
        </div>

        {/* Center transport cluster */}
        <div className="flex shrink-0 items-center justify-center gap-1.5 sm:gap-2">
          <TrackNavButton direction="prev" onClick={onPrev} />
          <PlayPausePill isPlaying={isPlaying} onToggle={onTogglePlay} />
          <TrackNavButton direction="next" onClick={onNext} />
        </div>

        <div className="flex shrink-0 items-center justify-end gap-1 sm:gap-1.5">
          <SubtitleToggle
            active={subtitlesActive}
            onClick={onToggleSubtitles}
          />
          <LoopToggle
            mode={loopMode}
            onCycle={onCycleLoop}
            className="hidden min-[420px]:flex"
          />
          <FullscreenToggle
            isFullscreen={isFullscreen}
            onToggle={onToggleFullscreen}
          />
        </div>
      </div>
    </div>
  );
}
