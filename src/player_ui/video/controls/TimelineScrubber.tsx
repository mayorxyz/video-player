import { formatTimeHMS } from '../../../core/utils/format';
import { DottedTimelineScrubber } from '../../../core/components/DottedCapsuleControls';

interface TimelineScrubberProps {
  currentTime: number;
  duration: number;
  onSeek: (time: number) => void;
  dotCount?: number;
  className?: string;
}

export function TimelineScrubber({
  currentTime,
  duration,
  onSeek,
  dotCount = 16,
  className = '',
}: TimelineScrubberProps) {
  return (
    <div className={`flex w-full items-center gap-3 md:gap-4 ${className}`}>
      <span className="shrink-0 font-mono text-xs font-semibold text-on-surface/75 drop-shadow-[0_1px_4px_rgba(0,0,0,0.85)] tabular-nums md:text-[13px]">
        {formatTimeHMS(currentTime)}
      </span>

      <DottedTimelineScrubber
        value={currentTime}
        max={duration}
        onChange={onSeek}
        dotCount={dotCount}
      />

      <span className="shrink-0 font-mono text-xs font-medium text-on-surface-variant/65 drop-shadow-[0_1px_4px_rgba(0,0,0,0.85)] tabular-nums md:text-[13px]">
        {formatTimeHMS(duration)}
      </span>
    </div>
  );
}
