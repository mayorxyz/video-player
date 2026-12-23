import { Volume2, VolumeX } from 'lucide-react';
import { DottedVolumeCapsule } from '../../../core/components/DottedCapsuleControls';

interface VolumeCapsuleProps {
  volume: number;
  muted: boolean;
  onToggleMute: () => void;
  onChangeVolume: (value: number) => void;
  className?: string;
}

export function VolumeCapsule({
  volume,
  muted,
  onToggleMute,
  onChangeVolume,
  className = '',
}: VolumeCapsuleProps) {
  return (
    <div
      className={`hidden h-11 items-center gap-2 rounded-full bg-[#1B1D20]/85 pl-2.5 pr-2 ring-1 ring-[#2B2D32]/80 backdrop-blur-sm sm:flex ${className}`}
    >
      <button
        type="button"
        aria-label={muted ? 'Unmute' : 'Mute'}
        onClick={onToggleMute}
        className="flex h-7 w-7 items-center justify-center rounded-full text-on-surface hover:bg-[#2A2C30] cursor-pointer"
      >
        {muted || volume === 0 ? (
          <VolumeX className="h-4 w-4" />
        ) : (
          <Volume2 className="h-4 w-4" />
        )}
      </button>
      <DottedVolumeCapsule
        value={volume}
        max={2}
        muted={muted}
        onChange={onChangeVolume}
      />
    </div>
  );
}
