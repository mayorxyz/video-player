import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kinetik_theme.dart';

class PlayPausePill extends StatelessWidget {
  const PlayPausePill({
    super.key,
    required this.isPlaying,
    required this.onToggle,
  });

  final bool isPlaying;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 640;
    return Material(
      color: KinetikColors.pillCream,
      shape: const StadiumBorder(),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.45),
      child: InkWell(
        onTap: onToggle,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          width: compact ? 52 : 60,
          height: compact ? 32 : 36,
          child: Icon(
            isPlaying ? LucideIcons.pause : LucideIcons.play,
            size: compact ? 15 : 17,
            color: const Color(0xFF141518),
          ),
        ),
      ),
    );
  }
}
