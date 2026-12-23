import 'package:flutter/material.dart';

import '../theme/kinetik_theme.dart';
import '../utils/format.dart';

class DottedTimelineScrubber extends StatefulWidget {
  const DottedTimelineScrubber({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
    this.dotCount = 16,
    this.showHoverTime = true,
  });

  final double value;
  final double max;
  final ValueChanged<double> onChanged;
  final int dotCount;
  final bool showHoverTime;

  @override
  State<DottedTimelineScrubber> createState() => _DottedTimelineScrubberState();
}

class _DottedTimelineScrubberState extends State<DottedTimelineScrubber> {
  double? _hoverRatio;

  double get _safeMax => widget.max > 0 ? widget.max : 1.0;

  void _updateAt(Offset localPos, double width) {
    if (width <= 0) return;
    final ratio = clampDouble(localPos.dx / width, 0, 1);
    widget.onChanged(ratio * _safeMax);
  }

  @override
  Widget build(BuildContext context) {
    final pct = clampDouble(widget.value / _safeMax, 0, 1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final thumbLeft = clampDouble(pct * width, 5, (width - 5).clamp(5, double.infinity));

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onHover: (e) {
            if (width <= 0) return;
            setState(() => _hoverRatio = clampDouble(e.localPosition.dx / width, 0, 1));
          },
          onExit: (_) => setState(() => _hoverRatio = null),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _updateAt(d.localPosition, width),
            onHorizontalDragStart: (d) => _updateAt(d.localPosition, width),
            onHorizontalDragUpdate: (d) => _updateAt(d.localPosition, width),
            child: SizedBox(
              height: 22,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (widget.showHoverTime && _hoverRatio != null && widget.max > 0)
                    Positioned(
                      top: -28,
                      left: clampDouble(
                        _hoverRatio! * width - 24,
                        0,
                        (width - 48).clamp(0, double.infinity),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xD9111214),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Text(
                          formatTime(_hoverRatio! * _safeMax),
                          style: KinetikTheme.monoStyle(
                            size: 10.5,
                            color: KinetikColors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  Container(
                    height: 20,
                    width: width,
                    decoration: BoxDecoration(
                      color: const Color(0x401F2124),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Stack(
                        children: [
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: pct,
                            child: ColoredBox(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(widget.dotCount, (idx) {
                                final dotRatio = idx / (widget.dotCount > 1 ? widget.dotCount - 1 : 1);
                                final passed = dotRatio <= pct;
                                return Center(
                                  child: Container(
                                    width: 2.5,
                                    height: 2.5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: passed
                                          ? const Color(0x8CEAE9E6)
                                          : const Color(0x599A9CA2),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                          Positioned(
                            left: thumbLeft - 1.5,
                            top: 4,
                            bottom: 4,
                            width: 3,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xD9F5F4F1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class DottedVolumeCapsule extends StatelessWidget {
  const DottedVolumeCapsule({
    super.key,
    required this.value,
    required this.muted,
    required this.onChanged,
    this.max = 2.0,
    this.dotCount = 7,
  });

  final double value;
  final double max;
  final bool muted;
  final ValueChanged<double> onChanged;
  final int dotCount;

  @override
  Widget build(BuildContext context) {
    final displayVal = muted ? 0.0 : clampDouble(value, 0, max);
    final pct = displayVal / (max > 0 ? max : 1);

    return SizedBox(
      width: 96,
      height: 28,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          void updateAt(Offset localPos) {
            onChanged(clampDouble(localPos.dx / width, 0, 1) * max);
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => updateAt(d.localPosition),
            onHorizontalDragUpdate: (d) => updateAt(d.localPosition),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF26282B),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0xFF383A40)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: pct,
                      child: ColoredBox(
                        color: displayVal > 1.01
                            ? KinetikColors.accent
                            : const Color(0xFF626468),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(dotCount, (idx) {
                          final dotRatio = idx / (dotCount > 1 ? dotCount - 1 : 1);
                          return Center(
                            child: Container(
                              width: 3,
                              height: 3,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: dotRatio <= pct
                                    ? const Color(0xE6F5F4F1)
                                    : const Color(0x997A7C82),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    Positioned(
                      left: clampDouble(pct * width, 5, width - 5) - 1.75,
                      top: 6,
                      bottom: 6,
                      width: 3.5,
                      child: DecoratedBox(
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
          );
        },
      ),
    );
  }
}
