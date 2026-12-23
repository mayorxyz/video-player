import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/components/dotted_capsule_controls.dart';
import '../../../core/theme/kinetik_theme.dart';

class VolumeCapsule extends StatelessWidget {
  const VolumeCapsule({
    super.key,
    required this.volume,
    required this.muted,
    required this.onToggleMute,
    required this.onChangeVolume,
  });

  final double volume;
  final bool muted;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onChangeVolume;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 10, right: 8),
      decoration: BoxDecoration(
        color: KinetikColors.controlSurface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: KinetikColors.controlRing.withValues(alpha: 0.8),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onToggleMute,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 28,
              height: 28,
              child: Icon(
                muted || volume <= 0
                    ? LucideIcons.volumeX
                    : LucideIcons.volume2,
                size: 16,
                color: KinetikColors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 88,
            child: DottedVolumeCapsule(
              value: volume,
              max: 2.0,
              muted: muted,
              onChanged: onChangeVolume,
            ),
          ),
        ],
      ),
    );
  }
}
