import 'package:flutter/material.dart';

import '../../../core/types/media.dart';
import 'aspect_ratio_toggle.dart';
import 'fullscreen_toggle.dart';
import 'loop_toggle.dart';
import 'play_pause_pill.dart';
import 'speed_selector.dart';
import 'subtitle_toggle.dart';
import 'timeline_scrubber.dart';
import 'track_nav_button.dart';

/// Bottom video player control bar matching `VideoControlBar.tsx`:
/// Row 1: Scrubber
/// Row 2: [Speed] [FIT]  |  [Prev] [Play/Pause] [Next]  |  [Subtitles] [Loop] [Fullscreen]
class VideoControlBar extends StatelessWidget {
  const VideoControlBar({
    super.key,
    required this.currentTime,
    required this.duration,
    required this.speed,
    required this.aspectMode,
    required this.isPlaying,
    required this.loopMode,
    required this.subtitlesActive,
    required this.isFullscreen,
    required this.visible,
    required this.onSeek,
    required this.onSpeedChange,
    required this.onCycleAspect,
    required this.onPrev,
    required this.onTogglePlay,
    required this.onNext,
    required this.onCycleLoop,
    required this.onToggleSubtitles,
    required this.onToggleFullscreen,
  });

  final double currentTime;
  final double duration;
  final double speed;
  final AspectRatioMode aspectMode;
  final bool isPlaying;
  final LoopMode loopMode;
  final bool subtitlesActive;
  final bool isFullscreen;
  final bool visible;
  final ValueChanged<double> onSeek;
  final ValueChanged<double> onSpeedChange;
  final VoidCallback onCycleAspect;
  final VoidCallback onPrev;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onCycleLoop;
  final VoidCallback onToggleSubtitles;
  final VoidCallback onToggleFullscreen;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compactH = size.height <= 460;
    final showLoop = size.width >= 420;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: visible ? 1.0 : 0.0,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            compactH ? 20 : 14,
            0,
            compactH ? 20 : 14,
            (compactH ? 10 : 16) + bottomSafe,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TimelineScrubber(
                currentTime: currentTime,
                duration: duration,
                onSeek: onSeek,
              ),
              SizedBox(height: compactH ? 6 : 10),
              if (size.width >= 640)
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          SpeedSelector(speed: speed, onChange: onSpeedChange),
                          const SizedBox(width: 6),
                          AspectRatioToggle(
                            mode: aspectMode,
                            onCycle: onCycleAspect,
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TrackNavButton(
                          direction: TrackNavDirection.prev,
                          onPressed: onPrev,
                        ),
                        const SizedBox(width: 8),
                        PlayPausePill(
                          isPlaying: isPlaying,
                          onToggle: onTogglePlay,
                        ),
                        const SizedBox(width: 8),
                        TrackNavButton(
                          direction: TrackNavDirection.next,
                          onPressed: onNext,
                        ),
                      ],
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SubtitleToggle(
                            active: subtitlesActive,
                            onClick: onToggleSubtitles,
                          ),
                          if (showLoop) ...[
                            const SizedBox(width: 6),
                            LoopToggle(mode: loopMode, onCycle: onCycleLoop),
                          ],
                          const SizedBox(width: 6),
                          FullscreenToggle(
                            isFullscreen: isFullscreen,
                            onToggle: onToggleFullscreen,
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SpeedSelector(speed: speed, onChange: onSpeedChange),
                        const SizedBox(width: 4),
                        AspectRatioToggle(
                          mode: aspectMode,
                          onCycle: onCycleAspect,
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TrackNavButton(
                          direction: TrackNavDirection.prev,
                          onPressed: onPrev,
                        ),
                        const SizedBox(width: 6),
                        PlayPausePill(
                          isPlaying: isPlaying,
                          onToggle: onTogglePlay,
                        ),
                        const SizedBox(width: 6),
                        TrackNavButton(
                          direction: TrackNavDirection.next,
                          onPressed: onNext,
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SubtitleToggle(
                          active: subtitlesActive,
                          onClick: onToggleSubtitles,
                        ),
                        if (showLoop) ...[
                          const SizedBox(width: 4),
                          LoopToggle(mode: loopMode, onCycle: onCycleLoop),
                        ],
                        const SizedBox(width: 4),
                        FullscreenToggle(
                          isFullscreen: isFullscreen,
                          onToggle: onToggleFullscreen,
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
