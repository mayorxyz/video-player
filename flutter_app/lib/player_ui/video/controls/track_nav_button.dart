import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kinetik_theme.dart';

enum TrackNavDirection { prev, next }

class TrackNavButton extends StatelessWidget {
  const TrackNavButton({
    super.key,
    required this.direction,
    required this.onPressed,
  });

  final TrackNavDirection direction;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).width < 640 ? 30.0 : 34.0;
    return Tooltip(
      message: direction == TrackNavDirection.prev ? 'Previous' : 'Next',
      child: Material(
        color: KinetikColors.controlSurface.withValues(alpha: 0.85),
        shape: CircleBorder(
          side: BorderSide(
            color: KinetikColors.controlRing.withValues(alpha: 0.8),
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          hoverColor: const Color(0xFF26292D),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              direction == TrackNavDirection.prev
                  ? LucideIcons.skipBack
                  : LucideIcons.skipForward,
              size: 14,
              color: KinetikColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
