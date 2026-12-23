import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kinetik_theme.dart';

class SubtitleToggle extends StatelessWidget {
  const SubtitleToggle({
    super.key,
    required this.active,
    required this.onClick,
  });

  final bool active;
  final VoidCallback onClick;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).width < 640 ? 28.0 : 32.0;
    return Tooltip(
      message: 'Subtitles & audio',
      child: Material(
        color: active
            ? KinetikColors.accent
            : KinetikColors.controlSurface.withValues(alpha: 0.85),
        shape: CircleBorder(
          side: BorderSide(
            color: active
                ? KinetikColors.accent
                : KinetikColors.controlRing.withValues(alpha: 0.8),
          ),
        ),
        child: InkWell(
          onTap: onClick,
          customBorder: const CircleBorder(),
          hoverColor: active
              ? KinetikColors.accentHover
              : const Color(0xFF26292D),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              LucideIcons.captions,
              size: 14,
              color: active
                  ? KinetikColors.accentOnContainer
                  : KinetikColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
