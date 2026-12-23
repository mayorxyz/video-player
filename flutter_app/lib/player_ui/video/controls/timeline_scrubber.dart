import 'package:flutter/material.dart';

import '../../../core/components/dotted_capsule_controls.dart';
import '../../../core/theme/kinetik_theme.dart';
import '../../../core/utils/format.dart';

class TimelineScrubber extends StatelessWidget {
  const TimelineScrubber({
    super.key,
    required this.currentTime,
    required this.duration,
    required this.onSeek,
  });

  final double currentTime;
  final double duration;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    final safeDuration = duration.isFinite && duration > 0 ? duration : 0.0;
    final safeCurrent = currentTime.isFinite && currentTime > 0
        ? (safeDuration > 0 ? currentTime.clamp(0.0, safeDuration) : currentTime)
        : 0.0;
    final textShadow = [
      Shadow(
        color: Colors.black.withValues(alpha: 0.9),
        blurRadius: 6,
        offset: const Offset(0, 1),
      ),
    ];

    return Row(
      children: [
        Text(
          formatTime(safeCurrent),
          style: KinetikTheme.monoStyle(
            size: 11,
            weight: FontWeight.w500,
            color: KinetikColors.onSurface,
          ).copyWith(shadows: textShadow),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DottedTimelineScrubber(
            value: safeCurrent,
            max: safeDuration,
            onChanged: onSeek,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          formatTime(safeDuration),
          style: KinetikTheme.monoStyle(
            size: 11,
            weight: FontWeight.w500,
            color: KinetikColors.onSurface.withValues(alpha: 0.8),
          ).copyWith(shadows: textShadow),
        ),
      ],
    );
  }
}
