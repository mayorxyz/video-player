import 'package:flutter/material.dart';

import '../../../core/theme/kinetik_theme.dart';
import '../../../core/types/media.dart';

class AspectRatioToggle extends StatelessWidget {
  const AspectRatioToggle({
    super.key,
    required this.mode,
    required this.onCycle,
  });

  final AspectRatioMode mode;
  final VoidCallback onCycle;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 640;
    return Tooltip(
      message: 'Aspect ratio: ${mode.label}',
      child: Material(
        color: KinetikColors.controlSurface.withValues(alpha: 0.85),
        shape: StadiumBorder(
          side: BorderSide(
            color: KinetikColors.controlRing.withValues(alpha: 0.8),
          ),
        ),
        child: InkWell(
          onTap: onCycle,
          customBorder: const StadiumBorder(),
          hoverColor: const Color(0xFF26292D),
          child: Container(
            height: compact ? 28 : 32,
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
            alignment: Alignment.center,
            child: Text(
              mode.label,
              style: KinetikTheme.monoStyle(
                size: 11,
                weight: FontWeight.w600,
                color: KinetikColors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
