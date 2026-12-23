import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kinetik_theme.dart';
import '../../../core/utils/format.dart';

enum SideHudKind { volume, brightness }

/// Vertical dotted side HUD capsule for brightness (left) and volume (right,
/// 0–200% with orange→red boost gradient and 100% unity divider).
class SideHudCapsule extends StatefulWidget {
  const SideHudCapsule({
    super.key,
    required this.kind,
    required this.value,
    this.min = 0.0,
    this.max = 1.0,
    this.muted = false,
    required this.visible,
    required this.onChange,
    this.onInteractStart,
  });

  final SideHudKind kind;
  final double value;
  final double min;
  final double max;
  final bool muted;
  final bool visible;
  final ValueChanged<double> onChange;
  final VoidCallback? onInteractStart;

  @override
  State<SideHudCapsule> createState() => _SideHudCapsuleState();
}

class _SideHudCapsuleState extends State<SideHudCapsule> {
  bool _dragging = false;

  void _updateFromLocalY(double localY, double height) {
    if (height <= 0) return;
    final fromBottom = clampDouble(1.0 - (localY / height), 0.0, 1.0);
    widget.onChange(widget.min + fromBottom * (widget.max - widget.min));
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final trackH = screenH <= 360
        ? 80.0
        : screenH <= 440
            ? 96.0
            : 120.0;
    const trackW = 18.0;

    final effectiveVal = widget.kind == SideHudKind.volume && widget.muted
        ? 0.0
        : clampDouble(widget.value, widget.min, widget.max);
    final span = (widget.max - widget.min) == 0 ? 1.0 : (widget.max - widget.min);
    final ratio = clampDouble((effectiveVal - widget.min) / span, 0.0, 1.0);
    final displayPct = (effectiveVal * 100).round();
    final isBoosted = widget.kind == SideHudKind.volume &&
        !widget.muted &&
        effectiveVal > 1.005;
    final unityRatio = widget.kind == SideHudKind.volume && widget.max > 1.0
        ? clampDouble((1.0 - widget.min) / span, 0.0, 1.0)
        : null;

    final labelColor =
        isBoosted ? KinetikColors.boostLabel : KinetikColors.onSurface;
    final shadow = [
      Shadow(
        color: Colors.black.withValues(alpha: 0.9),
        blurRadius: 6,
        offset: const Offset(0, 1),
      ),
    ];

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: (widget.visible || _dragging) ? 1.0 : 0.08,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$displayPct%',
            style: KinetikTheme.monoStyle(
              size: 10,
              weight: FontWeight.w600,
              color: labelColor,
            ).copyWith(shadows: shadow),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onVerticalDragStart: (d) {
              setState(() => _dragging = true);
              widget.onInteractStart?.call();
              _updateFromLocalY(d.localPosition.dy, trackH);
            },
            onVerticalDragUpdate: (d) {
              widget.onInteractStart?.call();
              _updateFromLocalY(d.localPosition.dy, trackH);
            },
            onVerticalDragEnd: (_) => setState(() => _dragging = false),
            onVerticalDragCancel: () => setState(() => _dragging = false),
            onTapDown: (d) {
              widget.onInteractStart?.call();
              _updateFromLocalY(d.localPosition.dy, trackH);
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: trackW,
                height: trackH,
                decoration: BoxDecoration(
                  color: const Color(0xCC1C1E20),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xCC35383E)),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Fill from bottom
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: trackH * ratio,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: widget.kind == SideHudKind.volume && isBoosted
                              ? const LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [
                                    KinetikColors.accent,
                                    KinetikColors.accent,
                                    KinetikColors.boostRed,
                                  ],
                                  stops: [0.0, 0.5, 1.0],
                                )
                              : null,
                          color: widget.kind == SideHudKind.volume
                              ? (isBoosted
                                  ? null
                                  : KinetikColors.accent.withValues(alpha: 0.9))
                              : const Color(0xE6F2EFE9),
                        ),
                      ),
                    ),
                    // 100% unity divider
                    if (unityRatio != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: trackH * unityRatio,
                        child: Container(
                          height: 1.5,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                    // Hardware dots
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(7, (idx) {
                            final dotRatio = (6 - idx) / 6.0;
                            final active = dotRatio <= ratio;
                            return Container(
                              width: 2.5,
                              height: 2.5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: active
                                    ? const Color(0xB3141518)
                                    : const Color(0x998D9096),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                    // Horizontal thumb bar
                    Positioned(
                      left: (trackW - 10) / 2,
                      bottom: (trackH * ratio - 1.5).clamp(4.0, trackH - 7.0),
                      child: Container(
                        width: 10,
                        height: 3,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F4F1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Icon(
            widget.kind == SideHudKind.brightness
                ? LucideIcons.sun
                : (widget.muted || effectiveVal <= 0
                    ? LucideIcons.volumeX
                    : LucideIcons.volume2),
            size: 14,
            color: labelColor,
          ),
        ],
      ),
    );
  }
}
