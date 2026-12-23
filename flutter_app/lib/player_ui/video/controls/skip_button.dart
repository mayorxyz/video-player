import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kinetik_theme.dart';

/// Optional reusable skip button (kept to mirror the TS module layout;
/// double-tap wave seeking replaced bottom 10s skip buttons in the main bar).
class SkipButton extends StatelessWidget {
  const SkipButton({
    super.key,
    required this.direction,
    required this.seconds,
    required this.onPressed,
  });

  final bool direction; // true = forward, false = backward
  final int seconds;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${direction ? "Forward" : "Back"} ${seconds}s',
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
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              direction ? LucideIcons.rotateCw : LucideIcons.rotateCcw,
              size: 14,
              color: KinetikColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
