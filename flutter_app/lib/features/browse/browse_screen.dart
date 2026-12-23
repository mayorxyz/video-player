import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/components/state_views.dart';
import '../../core/theme/kinetik_theme.dart';
import '../../core/types/media.dart';
import '../../core/utils/format.dart';
import '../../services/library_presets.dart';

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({
    super.key,
    required this.items,
    required this.recentOpenedIds,
    required this.settings,
    required this.onToggleHidden,
    required this.onOpenFiles,
    required this.onOpenFolder,
    required this.onOpenNetworkUrl,
    required this.onPlayMedia,
    required this.onRequestStoragePermission,
  });

  final List<MediaItem> items;
  final List<String> recentOpenedIds;
  final AppSettings settings;
  final VoidCallback onToggleHidden;
  final VoidCallback onOpenFiles;
  final VoidCallback onOpenFolder;
  final VoidCallback onOpenNetworkUrl;
  final ValueChanged<MediaItem> onPlayMedia;
  final VoidCallback onRequestStoragePermission;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final List<String> _pathStack = [];
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<BrowseEntry> _currentEntries(List<BrowseEntry> tree) {
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final flat = <BrowseEntry>[];
      void walk(List<BrowseEntry> nodes) {
        for (final node in nodes) {
          if (!widget.settings.showHiddenFiles && node.hidden) continue;
          if (node.name.toLowerCase().contains(q)) flat.add(node);
          if (node.children.isNotEmpty) walk(node.children);
        }
      }

      walk(tree);
      return flat;
    }

    var level = tree;
    for (final seg in _pathStack) {
      final match = level
          .where((e) => e.isDirectory && e.name == seg)
          .firstOrNull;
      if (match == null) return const [];
      level = match.children;
    }
    final filtered = level
        .where((e) => widget.settings.showHiddenFiles || !e.hidden)
        .toList();
    filtered.sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return filtered;
  }

  void _onEntryTap(BrowseEntry entry) {
    if (entry.isDirectory) {
      _searchCtrl.clear();
      setState(() {
        _query = '';
        _pathStack.add(entry.name);
      });
      return;
    }
    if (entry.mediaId != null) {
      final match =
          widget.items.where((i) => i.id == entry.mediaId).firstOrNull;
      if (match != null) widget.onPlayMedia(match);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 960;
    final tree = buildBrowseTree(widget.items);
    final entries = _currentEntries(tree);
    final recentFiles = widget.recentOpenedIds
        .map((id) => widget.items.where((i) => i.id == id).firstOrNull)
        .whereType<MediaItem>()
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Browse',
                  style: KinetikTheme.displayStyle(
                    size: isWide ? 36 : 28,
                    weight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Local storage, folders, and network streams',
                  style: KinetikTheme.bodyStyle(
                    size: 13.5,
                    color: KinetikColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Material(
              color: widget.settings.showHiddenFiles
                  ? KinetikColors.surfaceHighest
                  : KinetikColors.surfaceLow,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                onTap: widget.onToggleHidden,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        widget.settings.showHiddenFiles
                            ? LucideIcons.eye
                            : LucideIcons.eyeOff,
                        size: 15,
                        color: widget.settings.showHiddenFiles
                            ? KinetikColors.accent
                            : KinetikColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.settings.showHiddenFiles
                            ? 'Hidden files shown'
                            : 'Show hidden files',
                        style: KinetikTheme.bodyStyle(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: widget.settings.showHiddenFiles
                              ? KinetikColors.accent
                              : KinetikColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Quick open actions
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 600 ? 3 : 1;
            const gap = 12.0;
            final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: w,
                  child: _QuickActionCard(
                    icon: LucideIcons.upload,
                    title: 'Open file',
                    subtitle: 'Video or audio from device',
                    accent: true,
                    onTap: widget.onOpenFiles,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _QuickActionCard(
                    icon: LucideIcons.folderPlus,
                    title: 'Open folder',
                    subtitle: 'Scan directory recursively',
                    onTap: widget.onOpenFolder,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _QuickActionCard(
                    icon: LucideIcons.globe,
                    title: 'Open network URL',
                    subtitle: 'HTTP or HTTPS stream',
                    onTap: widget.onOpenNetworkUrl,
                  ),
                ),
              ],
            );
          },
        ),

        if (recentFiles.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            'Recently opened',
            style: KinetikTheme.displayStyle(
              size: 18,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recentFiles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, idx) {
                final file = recentFiles[idx];
                return SizedBox(
                  width: 256,
                  child: Material(
                    color: KinetikColors.surfaceLow,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => widget.onPlayMedia(file),
                      borderRadius: BorderRadius.circular(16),
                      hoverColor: KinetikColors.surfaceContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: KinetikColors.surfaceHigh,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                file.kind == MediaKind.video
                                    ? LucideIcons.fileVideo
                                    : LucideIcons.fileAudio,
                                size: 18,
                                color: KinetikColors.accent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    file.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KinetikTheme.bodyStyle(
                                      size: 13.5,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${formatTime(file.duration)} · ${formatBytes(file.sizeBytes)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KinetikTheme.monoStyle(
                                      size: 11,
                                      color: KinetikColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 28),

        if (widget.settings.storagePermissionState ==
            PermissionStateValue.denied)
          PermissionDeniedState(
            onRequestAgain: widget.onRequestStoragePermission,
            onUseFallback: widget.onOpenFiles,
          )
        else ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  InkWell(
                    onTap: () {
                      _searchCtrl.clear();
                      setState(() {
                        _pathStack.clear();
                        _query = '';
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.hardDrive,
                            size: 15,
                            color: KinetikColors.accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Local storage',
                            style: KinetikTheme.bodyStyle(
                              size: 13.5,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (var i = 0; i < _pathStack.length; i++) ...[
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 14,
                      color: KinetikColors.outline,
                    ),
                    InkWell(
                      onTap: () => setState(
                        () => _pathStack.removeRange(i + 1, _pathStack.length),
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          _pathStack[i],
                          style: KinetikTheme.bodyStyle(
                            size: 13.5,
                            weight: FontWeight.w500,
                            color: KinetikColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(
                width: screenW >= 640 ? 256 : double.infinity,
                height: 36,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: KinetikTheme.bodyStyle(size: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Search files',
                    hintStyle: KinetikTheme.bodyStyle(
                      size: 13.5,
                      color: KinetikColors.outline,
                    ),
                    filled: true,
                    fillColor: KinetikColors.surfaceLow,
                    prefixIcon: const Icon(
                      LucideIcons.search,
                      size: 16,
                      color: KinetikColors.outline,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 14),
                            color: KinetikColors.outline,
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: KinetikColors.accent),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (entries.isEmpty)
            EmptyState(
              title: 'Empty folder',
              description: _query.trim().isNotEmpty
                  ? 'No files match this search term.'
                  : 'No visible media files in this directory.',
              actionLabel:
                  _query.trim().isNotEmpty ? 'Clear search' : 'Open file',
              onAction: _query.trim().isNotEmpty
                  ? () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    }
                  : widget.onOpenFiles,
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: KinetikColors.surfaceLow,
                child: Column(
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      Builder(
                        builder: (_) {
                          final entry = entries[i];
                          final childCount = entry.children
                              .where((c) =>
                                  widget.settings.showHiddenFiles || !c.hidden)
                              .length;
                          final subtitle = entry.isDirectory
                              ? '$childCount items'
                              : '${formatBytes(entry.sizeBytes ?? 0)} · ${formatRelativeDate(entry.modifiedAt)}';
                          return InkWell(
                            onTap: () => _onEntryTap(entry),
                            hoverColor: KinetikColors.surfaceContainer,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: KinetikColors.surfaceHigh,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      entry.isDirectory
                                          ? LucideIcons.folder
                                          : (entry.kind == MediaKind.video
                                              ? LucideIcons.fileVideo
                                              : LucideIcons.fileAudio),
                                      size: 18,
                                      color: entry.isDirectory
                                          ? KinetikColors.accent
                                          : KinetikColors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: KinetikTheme.bodyStyle(
                                            size: 14,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '$subtitle${entry.hidden ? ' · Hidden' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: KinetikTheme.bodyStyle(
                                            size: 12,
                                            color:
                                                KinetikColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (entry.isDirectory)
                                    const Icon(
                                      LucideIcons.chevronRight,
                                      size: 16,
                                      color: KinetikColors.outline,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      if (i < entries.length - 1)
                        Divider(
                          height: 1,
                          color: KinetikColors.outlineVariant
                              .withValues(alpha: 0.2),
                        ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KinetikColors.surfaceLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: KinetikColors.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent
                      ? KinetikColors.accent
                      : KinetikColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: accent
                      ? KinetikColors.accentOnContainer
                      : KinetikColors.onSurface,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KinetikTheme.bodyStyle(
                        size: 14,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KinetikTheme.bodyStyle(
                        size: 12,
                        color: KinetikColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
