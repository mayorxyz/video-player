import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kinetik_theme.dart';
import '../../../core/types/media.dart';

class LoopToggle extends StatelessWidget {
  const LoopToggle({
    super.key,
    required this.mode,
    required this.onCycle,
  });

  final LoopMode mode;
  final VoidCallback onCycle;

  @override
  Widget build(BuildContext context) {
    final active = mode != LoopMode.off;
    final size = MediaQuery.sizeOf(context).width < 640 ? 28.0 : 32.0;
    final label = mode == LoopMode.one
        ? 'Loop one'
        : mode == LoopMode.all
            ? 'Loop all'
            : 'Loop off';
    return Tooltip(
      message: label,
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
          onTap: onCycle,
          customBorder: const CircleBorder(),
          hoverColor: active
              ? KinetikColors.accentHover
              : const Color(0xFF26292D),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              mode == LoopMode.one ? LucideIcons.repeat1 : LucideIcons.repeat,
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
