import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/kinetik_theme.dart';

class SelectOption<T> {
  const SelectOption({
    required this.value,
    required this.label,
    this.description,
  });

  final T value;
  final String label;
  final String? description;
}

class CustomSelect<T> extends StatefulWidget {
  const CustomSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder = 'Select…',
    this.large = false,
    this.mono = false,
    this.expand = false,
    this.menuMinWidth = 168,
  });

  final T value;
  final List<SelectOption<T>> options;
  final ValueChanged<T> onChanged;
  final String placeholder;
  final bool large;
  final bool mono;
  final bool expand;
  final double menuMinWidth;

  @override
  State<CustomSelect<T>> createState() => _CustomSelectState<T>();
}

class _CustomSelectState<T> extends State<CustomSelect<T>> {
  final GlobalKey _triggerKey = GlobalKey();
  bool _open = false;

  Future<void> _showPopover() async {
    final renderBox = _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !mounted) return;

    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;
    final screen = MediaQuery.of(context).size;
    final width = (widget.menuMinWidth > size.width ? widget.menuMinWidth : size.width)
        .clamp(140.0, screen.width - 24);

    setState(() => _open = true);

    final selected = await showDialog<T>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) {
        final estimatedHeight = (widget.options.length * 52.0 + 16).clamp(80.0, 280.0);
        final spaceBelow = screen.height - (offset.dy + size.height) - 16;
        final openUp = spaceBelow < estimatedHeight && offset.dy > spaceBelow;
        final top = openUp
            ? (offset.dy - 8 - estimatedHeight).clamp(12.0, screen.height - estimatedHeight - 12)
            : (offset.dy + size.height + 8).clamp(12.0, screen.height - estimatedHeight - 12);
        final left = (offset.dx + size.width - width).clamp(12.0, screen.width - width - 12);

        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              width: width,
              child: Material(
                color: KinetikColors.surfaceContainer.withValues(alpha: 0.98),
                elevation: 16,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 280),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(6),
                    itemCount: widget.options.length,
                    itemBuilder: (_, idx) {
                      final opt = widget.options[idx];
                      final isSelected = opt.value == widget.value;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(ctx).pop(opt.value),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: isSelected
                                ? KinetikColors.accent.withValues(alpha: 0.15)
                                : Colors.transparent,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      opt.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: (widget.mono
                                              ? KinetikTheme.monoStyle(
                                                  size: 12,
                                                  weight: FontWeight.w600,
                                                  color: isSelected
                                                      ? KinetikColors.accent
                                                      : KinetikColors.onSurface,
                                                )
                                              : KinetikTheme.bodyStyle(
                                                  size: 12.5,
                                                  weight: FontWeight.w600,
                                                  color: isSelected
                                                      ? KinetikColors.accent
                                                      : KinetikColors.onSurface,
                                                )),
                                    ),
                                    if (opt.description != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        opt.description!,
                                        overflow: TextOverflow.ellipsis,
                                        style: KinetikTheme.bodyStyle(
                                          size: 11,
                                          color: KinetikColors.outline,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 8),
                                const Icon(
                                  LucideIcons.check,
                                  size: 14,
                                  color: KinetikColors.accent,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (mounted) setState(() => _open = false);
    if (selected != null) widget.onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.options.where((o) => o.value == widget.value).firstOrNull;
    final height = widget.large ? 40.0 : 36.0;

    return GestureDetector(
      key: _triggerKey,
      onTap: _showPopover,
      child: Container(
        height: height,
        width: widget.expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(horizontal: widget.large ? 16 : 14),
        decoration: BoxDecoration(
          color: _open ? KinetikColors.surfaceHigh : KinetikColors.surfaceLow,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: _open
                ? KinetikColors.accent.withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                selected?.label ?? widget.placeholder,
                overflow: TextOverflow.ellipsis,
                style: widget.mono
                    ? KinetikTheme.monoStyle(
                        size: widget.large ? 13 : 12,
                        weight: FontWeight.w600,
                        color: selected != null
                            ? KinetikColors.onSurface
                            : KinetikColors.outline,
                      )
                    : KinetikTheme.bodyStyle(
                        size: widget.large ? 13.5 : 12,
                        weight: FontWeight.w600,
                        color: selected != null
                            ? KinetikColors.onSurface
                            : KinetikColors.outline,
                      ),
              ),
            ),
            const SizedBox(width: 8),
            AnimatedRotation(
              turns: _open ? 0.5 : 0,
              duration: const Duration(milliseconds: 150),
              child: Icon(
                LucideIcons.chevronDown,
                size: 14,
                color: _open ? KinetikColors.accent : KinetikColors.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
