import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/kinetik_theme.dart';

const List<double> _defaultSpeeds = [0.5, 1.0, 1.25, 1.5, 2.0];

String _formatSpeed(double rate) =>
    rate == rate.roundToDouble() ? '${rate.toInt()}x' : '${rate}x';

class SpeedSelector extends StatefulWidget {
  const SpeedSelector({
    super.key,
    required this.speed,
    required this.onChange,
    this.options = _defaultSpeeds,
  });

  final double speed;
  final List<double> options;
  final ValueChanged<double> onChange;

  @override
  State<SpeedSelector> createState() => _SpeedSelectorState();
}

class _SpeedSelectorState extends State<SpeedSelector> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlay;
  Timer? _autoClose;

  @override
  void dispose() {
    _autoClose?.cancel();
    _removeOverlay();
    super.dispose();
  }

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  void _scheduleClose([Duration delay = const Duration(seconds: 3)]) {
    _autoClose?.cancel();
    _autoClose = Timer(delay, () {
      if (mounted) _close();
    });
  }

  void _close() {
    _autoClose?.cancel();
    _removeOverlay();
    if (mounted) setState(() {});
  }

  void _toggle() {
    if (_overlay != null) {
      _close();
      return;
    }
    final screenW = MediaQuery.sizeOf(context).width;
    _overlay = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _close,
            ),
          ),
          CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.topLeft,
            followerAnchor: Alignment.bottomLeft,
            offset: const Offset(0, -8),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: screenW - 24),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: KinetikColors.controlSurface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFF32353B)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: widget.options.map((rate) {
                        final active = (widget.speed - rate).abs() < 0.01;
                        return InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () {
                            widget.onChange(rate);
                            _scheduleClose(const Duration(milliseconds: 280));
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? KinetikColors.accent
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _formatSpeed(rate),
                              style: KinetikTheme.monoStyle(
                                size: 11,
                                weight: FontWeight.w600,
                                color: active
                                    ? KinetikColors.accentOnContainer
                                    : const Color(0xFFC7C6CB),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    Overlay.of(context).insert(_overlay!);
    _scheduleClose();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 640;
    final expanded = _overlay != null;
    return CompositedTransformTarget(
      link: _layerLink,
      child: Material(
        color: expanded
            ? KinetikColors.accent
            : KinetikColors.controlSurface.withValues(alpha: 0.85),
        shape: StadiumBorder(
          side: BorderSide(
            color: expanded
                ? KinetikColors.accent
                : KinetikColors.controlRing.withValues(alpha: 0.8),
          ),
        ),
        child: InkWell(
          onTap: _toggle,
          customBorder: const StadiumBorder(),
          child: Container(
            height: compact ? 28 : 32,
            constraints: BoxConstraints(minWidth: compact ? 38 : 44),
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
            alignment: Alignment.center,
            child: Text(
              _formatSpeed(widget.speed),
              style: KinetikTheme.monoStyle(
                size: 11,
                weight: FontWeight.w600,
                color: expanded
                    ? KinetikColors.accentOnContainer
                    : KinetikColors.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
