import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/kinetik_theme.dart';
import '../types/media.dart';

/// Viewport-clamped overflow menu button matching the TypeScript
/// `MediaContextMenu`. Uses a positioned overlay dialog so menus never clip
/// inside scrollable lists or outside screen edges.
class MediaContextMenu extends StatelessWidget {
  const MediaContextMenu({
    super.key,
    required this.item,
    required this.playlists,
    required this.onPlay,
    required this.onAddToQueue,
    required this.onMarkPlayed,
    required this.onMarkUnplayed,
    required this.onRename,
    required this.onInfo,
    required this.onDelete,
    required this.onShare,
    required this.onAddToPlaylist,
  });

  final MediaItem item;
  final List<Playlist> playlists;
  final VoidCallback onPlay;
  final VoidCallback onAddToQueue;
  final VoidCallback onMarkPlayed;
  final VoidCallback onMarkUnplayed;
  final VoidCallback onRename;
  final VoidCallback onInfo;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final ValueChanged<String> onAddToPlaylist;

  static const double _margin = 12;
  static const double _menuWidth = 216;

  void _openMenu(BuildContext context) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final offset = renderBox.localToGlobal(Offset.zero);
    final triggerRect = offset & renderBox.size;

    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogCtx) => _ContextMenuOverlay(
        anchorRect: triggerRect,
        margin: _margin,
        menuWidth: _menuWidth,
        playlists: playlists,
        onPlay: onPlay,
        onAddToQueue: onAddToQueue,
        onMarkPlayed: onMarkPlayed,
        onMarkUnplayed: onMarkUnplayed,
        onRename: onRename,
        onInfo: onInfo,
        onDelete: onDelete,
        onShare: onShare,
        onAddToPlaylist: onAddToPlaylist,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openMenu(context),
        customBorder: const CircleBorder(),
        hoverColor: KinetikColors.surfaceHigh,
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            LucideIcons.ellipsisVertical,
            size: 16,
            color: KinetikColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ContextMenuOverlay extends StatefulWidget {
  const _ContextMenuOverlay({
    required this.anchorRect,
    required this.margin,
    required this.menuWidth,
    required this.playlists,
    required this.onPlay,
    required this.onAddToQueue,
    required this.onMarkPlayed,
    required this.onMarkUnplayed,
    required this.onRename,
    required this.onInfo,
    required this.onDelete,
    required this.onShare,
    required this.onAddToPlaylist,
  });

  final Rect anchorRect;
  final double margin;
  final double menuWidth;
  final List<Playlist> playlists;
  final VoidCallback onPlay;
  final VoidCallback onAddToQueue;
  final VoidCallback onMarkPlayed;
  final VoidCallback onMarkUnplayed;
  final VoidCallback onRename;
  final VoidCallback onInfo;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final ValueChanged<String> onAddToPlaylist;

  @override
  State<_ContextMenuOverlay> createState() => _ContextMenuOverlayState();
}

class _ContextMenuOverlayState extends State<_ContextMenuOverlay> {
  bool _showPlaylists = false;

  void _runAndClose(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final minX = widget.margin + padding.left;
    final maxX = screen.width - widget.margin - padding.right;
    final minY = widget.margin + padding.top;
    final maxY = screen.height - widget.margin - padding.bottom;

    final availableW = (maxX - minX).clamp(160.0, screen.width);
    final menuW = widget.menuWidth.clamp(160.0, availableW);
    final maxH = (maxY - minY).clamp(160.0, screen.height);

    // Horizontal: align right edge with trigger right edge, clamped.
    var left = widget.anchorRect.right - menuW;
    if (left < minX) left = minX;
    if (left + menuW > maxX) left = (maxX - menuW).clamp(minX, maxX);

    // Vertical: estimate height and flip upward when near bottom edge.
    final playlistExtra = _showPlaylists
        ? (widget.playlists.isEmpty
            ? 34.0
            : (widget.playlists.length.clamp(1, 6) * 32.0 + 10.0))
        : 0.0;
    final estimatedH = (356.0 + playlistExtra).clamp(160.0, maxH);
    final spaceBelow = maxY - widget.anchorRect.bottom;
    final spaceAbove = widget.anchorRect.top - minY;

    double top;
    if (spaceBelow >= estimatedH + 6 || spaceBelow >= spaceAbove) {
      top = (widget.anchorRect.bottom + 6).clamp(minY, maxY - estimatedH);
    } else {
      top = (widget.anchorRect.top - 6 - estimatedH).clamp(minY, maxY);
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => Navigator.of(context).pop(),
      child: Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: menuW,
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxH),
                child: Material(
                  color: KinetikColors.surfaceHigh,
                  elevation: 16,
                  shadowColor: Colors.black.withValues(alpha: 0.7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _MenuRow(
                          icon: LucideIcons.play,
                          iconColor: KinetikColors.accent,
                          label: 'Play',
                          onTap: () => _runAndClose(widget.onPlay),
                        ),
                        _MenuRow(
                          icon: LucideIcons.listEnd,
                          label: 'Add to play queue',
                          onTap: () => _runAndClose(widget.onAddToQueue),
                        ),
                        _MenuRow(
                          icon: LucideIcons.circleCheck,
                          label: 'Mark as played',
                          onTap: () => _runAndClose(widget.onMarkPlayed),
                        ),
                        _MenuRow(
                          icon: LucideIcons.circle,
                          label: 'Mark as not played',
                          onTap: () => _runAndClose(widget.onMarkUnplayed),
                        ),
                        const _MenuDivider(),
                        _MenuRow(
                          icon: LucideIcons.pencil,
                          label: 'Rename',
                          onTap: () => _runAndClose(widget.onRename),
                        ),
                        _MenuRow(
                          icon: LucideIcons.listPlus,
                          label: 'Add to playlist',
                          trailing: Icon(
                            _showPlaylists
                                ? LucideIcons.chevronDown
                                : LucideIcons.chevronRight,
                            size: 14,
                            color: KinetikColors.outline,
                          ),
                          onTap: () =>
                              setState(() => _showPlaylists = !_showPlaylists),
                        ),
                        if (_showPlaylists)
                          Container(
                            margin: const EdgeInsets.only(
                                left: 12, top: 2, bottom: 4),
                            padding: const EdgeInsets.only(left: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: KinetikColors.outlineVariant
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                            ),
                            child: widget.playlists.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      'No playlists yet',
                                      style: KinetikTheme.bodyStyle(
                                        size: 12,
                                        color: KinetikColors.outline,
                                      ),
                                    ),
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: widget.playlists.map((pl) {
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () => _runAndClose(
                                          () => widget.onAddToPlaylist(pl.id),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 7,
                                          ),
                                          child: Text(
                                            pl.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: KinetikTheme.bodyStyle(
                                              size: 12,
                                              color: KinetikColors
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                          ),
                        _MenuRow(
                          icon: LucideIcons.info,
                          label: 'Info',
                          onTap: () => _runAndClose(widget.onInfo),
                        ),
                        _MenuRow(
                          icon: LucideIcons.share2,
                          label: 'Share',
                          onTap: () => _runAndClose(widget.onShare),
                        ),
                        const _MenuDivider(),
                        _MenuRow(
                          icon: LucideIcons.trash2,
                          iconColor: KinetikColors.error,
                          textColor: KinetikColors.error,
                          hoverColor: KinetikColors.errorContainer
                              .withValues(alpha: 0.45),
                          label: 'Delete',
                          onTap: () => _runAndClose(widget.onDelete),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.textColor,
    this.hoverColor,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? textColor;
  final Color? hoverColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      hoverColor: hoverColor ?? KinetikColors.surfaceHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: iconColor ?? KinetikColors.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KinetikTheme.bodyStyle(
                  size: 13.5,
                  color: textColor ?? KinetikColors.onSurface,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      height: 1,
      color: KinetikColors.outlineVariant.withValues(alpha: 0.30),
    );
  }
}
