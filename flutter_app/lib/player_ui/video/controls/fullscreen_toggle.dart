import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kinetik_theme.dart';

class FullscreenToggle extends StatelessWidget {
  const FullscreenToggle({
    super.key,
    required this.isFullscreen,
    required this.onToggle,
  });

  final bool isFullscreen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).width < 640 ? 28.0 : 32.0;
    return Tooltip(
      message: isFullscreen ? 'Exit fullscreen' : 'Fullscreen',
      child: Material(
        color: KinetikColors.controlSurface.withValues(alpha: 0.85),
        shape: CircleBorder(
          side: BorderSide(
            color: KinetikColors.controlRing.withValues(alpha: 0.8),
          ),
        ),
        child: InkWell(
          onTap: onToggle,
          customBorder: const CircleBorder(),
          hoverColor: const Color(0xFF26292D),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              isFullscreen ? LucideIcons.minimize2 : LucideIcons.maximize2,
              size: 14,
              color: KinetikColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
