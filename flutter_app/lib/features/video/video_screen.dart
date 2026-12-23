import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/components/artwork_frame.dart';
import '../../core/components/custom_select.dart';
import '../../core/components/media_context_menu.dart';
import '../../core/components/state_views.dart';
import '../../core/theme/kinetik_theme.dart';
import '../../core/types/media.dart';
import '../../core/utils/format.dart';

const List<SelectOption<SortOption>> _sortOptions = [
  SelectOption(
    value: SortOption.date,
    label: 'Recent',
    description: 'Newest added first',
  ),
  SelectOption(
    value: SortOption.title,
    label: 'Title',
    description: 'Alphabetical A–Z',
  ),
  SelectOption(
    value: SortOption.duration,
    label: 'Duration',
    description: 'Longest first',
  ),
  SelectOption(
    value: SortOption.size,
    label: 'Size',
    description: 'Largest files first',
  ),
];

class _VideoFolderGroup {
  const _VideoFolderGroup({
    required this.folder,
    required this.name,
    required this.items,
    required this.previewPath,
    required this.totalSize,
    required this.latestAddedAt,
    required this.totalDuration,
  });

  final String folder;
  final String name;
  final List<MediaItem> items;
  final String? previewPath;
  final int totalSize;
  final int latestAddedAt;
  final double totalDuration;
}

class VideoScreen extends StatefulWidget {
  const VideoScreen({
    super.key,
    required this.items,
    required this.history,
    required this.playlists,
    required this.settings,
    required this.isScanning,
    required this.onPlay,
    required this.onOpenFiles,
    required this.onAddToQueue,
    required this.onMarkPlayed,
    required this.onMarkUnplayed,
    required this.onRename,
    required this.onInfo,
    required this.onDelete,
    required this.onShare,
    required this.onAddToPlaylist,
  });

  final List<MediaItem> items;
  final Map<String, PlaybackHistoryEntry> history;
  final List<Playlist> playlists;
  final AppSettings settings;
  final bool isScanning;
  final void Function(MediaItem item, List<MediaItem> queue) onPlay;
  final VoidCallback onOpenFiles;
  final ValueChanged<MediaItem> onAddToQueue;
  final ValueChanged<MediaItem> onMarkPlayed;
  final ValueChanged<MediaItem> onMarkUnplayed;
  final ValueChanged<MediaItem> onRename;
  final ValueChanged<MediaItem> onInfo;
  final ValueChanged<MediaItem> onDelete;
  final ValueChanged<MediaItem> onShare;
  final void Function(MediaItem item, String playlistId) onAddToPlaylist;

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String? _selectedFolder;
  String _query = '';
  SortOption _sortBy = SortOption.date;
  ViewMode _viewMode = ViewMode.grid;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<MediaItem> get _videos => widget.items
      .where((i) =>
          i.kind == MediaKind.video &&
          (widget.settings.showHiddenFiles || !i.hidden))
      .toList();

  List<({MediaItem item, PlaybackHistoryEntry entry})> _recentVideos(
    List<MediaItem> videos,
  ) {
    final out = <({MediaItem item, PlaybackHistoryEntry entry})>[];
    for (final v in videos) {
      final entry = widget.history[v.id];
      if (entry != null && entry.lastPlayedAt > 0) {
        out.add((item: v, entry: entry));
      }
    }
    out.sort((a, b) => b.entry.lastPlayedAt.compareTo(a.entry.lastPlayedAt));
    return out.take(6).toList();
  }

  List<_VideoFolderGroup> _folderGroups(List<MediaItem> videos) {
    final map = <String, List<MediaItem>>{};
    for (final v in videos) {
      map.putIfAbsent(v.folder, () => []).add(v);
    }
    final groups = map.entries.map((e) {
      final list = e.value;
      MediaItem firstWithThumb = list.first;
      for (final item in list) {
        if (item.thumbnailPath != null && item.thumbnailPath!.isNotEmpty) {
          firstWithThumb = item;
          break;
        }
      }
      final totalSize = list.fold<int>(0, (sum, i) => sum + i.sizeBytes);
      final totalDur = list.fold<double>(0, (sum, i) => sum + i.duration);
      final latest =
          list.fold<int>(0, (m, i) => i.addedAt > m ? i.addedAt : m);
      return _VideoFolderGroup(
        folder: e.key,
        name: folderBaseName(e.key),
        items: list,
        previewPath: firstWithThumb.thumbnailPath,
        totalSize: totalSize,
        latestAddedAt: latest,
        totalDuration: totalDur,
      );
    }).toList();

    groups.sort((a, b) {
      switch (_sortBy) {
        case SortOption.title:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case SortOption.size:
          return b.totalSize.compareTo(a.totalSize);
        case SortOption.duration:
          return b.totalDuration.compareTo(a.totalDuration);
        case SortOption.date:
          return b.latestAddedAt.compareTo(a.latestAddedAt);
      }
    });
    return groups;
  }

  List<MediaItem> _filteredVideos(List<MediaItem> videos) {
    Iterable<MediaItem> list = _selectedFolder != null
        ? videos.where((v) => v.folder == _selectedFolder)
        : videos;
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((v) =>
          v.title.toLowerCase().contains(q) ||
          v.fileName.toLowerCase().contains(q) ||
          v.folder.toLowerCase().contains(q));
    }
    final sorted = list.toList();
    sorted.sort((a, b) {
      switch (_sortBy) {
        case SortOption.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case SortOption.duration:
          return b.duration.compareTo(a.duration);
        case SortOption.size:
          return b.sizeBytes.compareTo(a.sizeBytes);
        case SortOption.date:
          return b.addedAt.compareTo(a.addedAt);
      }
    });
    return sorted;
  }

  Widget _buildFolderCard(_VideoFolderGroup group) {
    return InkWell(
      onTap: () => setState(() => _selectedFolder = group.folder),
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Subtle stacked folder top lip behind preview
              Positioned(
                top: 0,
                left: 12,
                right: 12,
                height: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: KinetikColors.surfaceHighest.withValues(alpha: 0.85),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ArtworkFrame(
                  kind: MediaKind.video,
                  thumbnailPath: group.previewPath,
                  borderRadius: 16,
                  overlay: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.72),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: KinetikColors.obsidian.withValues(alpha: 0.86),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.folder,
                                size: 12,
                                color: KinetikColors.accent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${group.items.length}',
                                style: KinetikTheme.monoStyle(
                                  size: 11,
                                  weight: FontWeight.w600,
                                  color: KinetikColors.onSurface,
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
            ],
          ),
          const SizedBox(height: 10),
          Text(
            group.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KinetikTheme.bodyStyle(
              size: 14,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Folder · ${group.items.length} ${group.items.length == 1 ? 'video' : 'videos'} · ${formatBytes(group.totalSize)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KinetikTheme.bodyStyle(
              size: 12,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoCard(MediaItem item, List<MediaItem> queue) {
    final entry = widget.history[item.id];
    final progress =
        entry != null && entry.duration > 0 ? entry.position / entry.duration : 0.0;
    final res = formatResolution(item.width, item.height);
    final metaParts = <String>[
      if (res.isNotEmpty) res,
      formatBytes(item.sizeBytes),
      if (item.codec != null && item.codec!.isNotEmpty) item.codec!,
    ];

    return InkWell(
      onTap: () => widget.onPlay(item, queue),
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ArtworkFrame(
            kind: MediaKind.video,
            thumbnailPath: item.thumbnailPath,
            progress: progress,
            overlay: Align(
              alignment: Alignment.bottomRight,
              child: Container(
                margin: const EdgeInsets.all(10),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  formatTime(item.duration),
                  style: KinetikTheme.monoStyle(
                    size: 11,
                    color: KinetikColors.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KinetikTheme.bodyStyle(
                        size: 14,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaParts.join(' · '),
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
              MediaContextMenu(
                item: item,
                playlists: widget.playlists,
                onPlay: () => widget.onPlay(item, queue),
                onAddToQueue: () => widget.onAddToQueue(item),
                onMarkPlayed: () => widget.onMarkPlayed(item),
                onMarkUnplayed: () => widget.onMarkUnplayed(item),
                onRename: () => widget.onRename(item),
                onInfo: () => widget.onInfo(item),
                onDelete: () => widget.onDelete(item),
                onShare: () => widget.onShare(item),
                onAddToPlaylist: (pid) => widget.onAddToPlaylist(item, pid),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFolderRow(_VideoFolderGroup group) {
    final vPad = widget.settings.compactListRows ? 8.0 : 12.0;
    return InkWell(
      onTap: () => setState(() => _selectedFolder = group.folder),
      hoverColor: KinetikColors.surfaceContainer,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: vPad),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: ArtworkFrame(
                kind: MediaKind.video,
                thumbnailPath: group.previewPath,
                borderRadius: 12,
                overlay: Align(
                  alignment: Alignment.bottomLeft,
                  child: Container(
                    margin: const EdgeInsets.all(6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: KinetikColors.obsidian.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.folder,
                          size: 10,
                          color: KinetikColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${group.items.length}',
                          style: KinetikTheme.monoStyle(
                            size: 10,
                            weight: FontWeight.w600,
                            color: KinetikColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KinetikTheme.bodyStyle(
                      size: 14,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Folder · ${group.items.length} ${group.items.length == 1 ? 'video' : 'videos'} · ${formatBytes(group.totalSize)}',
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
    );
  }

  Widget _buildVideoRow(MediaItem item, List<MediaItem> queue) {
    final entry = widget.history[item.id];
    final progress =
        entry != null && entry.duration > 0 ? entry.position / entry.duration : 0.0;
    final res = formatResolution(item.width, item.height);
    final vPad = widget.settings.compactListRows ? 8.0 : 12.0;

    return InkWell(
      onTap: () => widget.onPlay(item, queue),
      hoverColor: KinetikColors.surfaceContainer,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: vPad),
        child: Row(
          children: [
            if (widget.settings.showThumbnailsInList) ...[
              SizedBox(
                width: 112,
                child: ArtworkFrame(
                  kind: MediaKind.video,
                  thumbnailPath: item.thumbnailPath,
                  borderRadius: 12,
                  progress: progress,
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KinetikTheme.bodyStyle(
                      size: 14,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatTime(item.duration)}${res.isNotEmpty ? ' · $res' : ''} · ${formatBytes(item.sizeBytes)}',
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
            MediaContextMenu(
              item: item,
              playlists: widget.playlists,
              onPlay: () => widget.onPlay(item, queue),
              onAddToQueue: () => widget.onAddToQueue(item),
              onMarkPlayed: () => widget.onMarkPlayed(item),
              onMarkUnplayed: () => widget.onMarkUnplayed(item),
              onRename: () => widget.onRename(item),
              onInfo: () => widget.onInfo(item),
              onDelete: () => widget.onDelete(item),
              onShare: () => widget.onShare(item),
              onAddToPlaylist: (pid) => widget.onAddToPlaylist(item, pid),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isScanning) {
      return const LoadingState(label: 'Indexing video library...');
    }

    final videos = _videos;
    final totalBytes = videos.fold<int>(0, (sum, i) => sum + i.sizeBytes);
    final recent = _recentVideos(videos);
    final showFolders = _selectedFolder == null && _query.trim().isEmpty;
    final folders = showFolders ? _folderGroups(videos) : <_VideoFolderGroup>[];
    final filtered = _filteredVideos(videos);

    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 960;
    final crossAxisCount = screenW >= 1024
        ? 3
        : screenW >= 640
            ? 2
            : 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 16,
          runSpacing: 14,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Video',
                  style: KinetikTheme.displayStyle(
                    size: isWide ? 36 : 28,
                    weight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${videos.length} ${videos.length == 1 ? 'file' : 'files'} · ${formatBytes(totalBytes)}',
                  style: KinetikTheme.bodyStyle(
                    size: 13.5,
                    color: KinetikColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: screenW >= 640 ? 240 : (screenW - 32).clamp(160, 320),
                  height: 36,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    style: KinetikTheme.bodyStyle(size: 13.5),
                    decoration: InputDecoration(
                      hintText: 'Search videos',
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
                        borderSide: const BorderSide(
                          color: KinetikColors.accent,
                        ),
                      ),
                    ),
                  ),
                ),
                CustomSelect<SortOption>(
                  value: _sortBy,
                  options: _sortOptions,
                  onChanged: (v) => setState(() => _sortBy = v),
                ),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: KinetikColors.surfaceLow,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ViewToggleBtn(
                        icon: LucideIcons.layoutGrid,
                        active: _viewMode == ViewMode.grid,
                        tooltip: 'Grid view',
                        onTap: () => setState(() => _viewMode = ViewMode.grid),
                      ),
                      _ViewToggleBtn(
                        icon: LucideIcons.list,
                        active: _viewMode == ViewMode.list,
                        tooltip: 'List view',
                        onTap: () => setState(() => _viewMode = ViewMode.list),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),

        // Continue watching row
        if (recent.isNotEmpty && _query.trim().isEmpty && _selectedFolder == null) ...[
          const SizedBox(height: 28),
          Text(
            'Continue watching',
            style: KinetikTheme.displayStyle(
              size: 18,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recent.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, idx) {
                final rec = recent[idx];
                final prog = rec.entry.duration > 0
                    ? rec.entry.position / rec.entry.duration
                    : 0.0;
                return SizedBox(
                  width: screenW >= 640 ? 148 : 132,
                  child: InkWell(
                    onTap: () => widget.onPlay(rec.item, videos),
                    borderRadius: BorderRadius.circular(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ArtworkFrame(
                          kind: MediaKind.video,
                          thumbnailPath: rec.item.thumbnailPath,
                          aspectRatio: 1,
                          borderRadius: 16,
                          progress: prog,
                          overlay: Align(
                            alignment: Alignment.bottomRight,
                            child: Container(
                              margin: const EdgeInsets.all(8),
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: KinetikColors.obsidian
                                    .withValues(alpha: 0.9),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.play,
                                size: 13,
                                color: KinetikColors.onSurface,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          rec.item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KinetikTheme.bodyStyle(
                            size: 12,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${formatTime(rec.entry.position)} / ${formatTime(rec.item.duration)}',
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
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 28),

        // Folder breadcrumb back pill
        if (_selectedFolder != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Material(
              color: KinetikColors.surfaceHigh,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                onTap: () => setState(() => _selectedFolder = null),
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.arrowLeft,
                        size: 14,
                        color: KinetikColors.accent,
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (screenW * 0.6).clamp(120, 240),
                        ),
                        child: Text(
                          folderBaseName(_selectedFolder!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KinetikTheme.bodyStyle(
                            size: 12.5,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '(${filtered.length})',
                        style: KinetikTheme.monoStyle(
                          size: 11,
                          color: KinetikColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Empty / Grid / List
        if (videos.isEmpty)
          EmptyState(
            title: 'No videos in library',
            description:
                'Open local video files or folders to start watching with subtitles and resume tracking.',
            actionLabel: 'Add video files',
            onAction: widget.onOpenFiles,
          )
        else if (filtered.isEmpty)
          EmptyState(
            title: 'No matching videos',
            description: 'Try clearing your search query or switching folders.',
            actionLabel: 'Clear search',
            onAction: () {
              _searchCtrl.clear();
              setState(() {
                _query = '';
                _selectedFolder = null;
              });
            },
          )
        else if (_viewMode == ViewMode.grid)
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 20.0;
              final itemW =
                  (constraints.maxWidth - gap * (crossAxisCount - 1)) /
                      crossAxisCount;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final g in folders)
                    SizedBox(width: itemW, child: _buildFolderCard(g)),
                  for (final v in filtered)
                    SizedBox(width: itemW, child: _buildVideoCard(v, filtered)),
                ],
              );
            },
          )
        else
          Container(
            decoration: BoxDecoration(
              color: KinetikColors.surfaceLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                for (var i = 0; i < folders.length; i++) ...[
                  _buildFolderRow(folders[i]),
                  if (i < folders.length - 1 || filtered.isNotEmpty)
                    Divider(
                      height: 1,
                      color: KinetikColors.outlineVariant.withValues(alpha: 0.2),
                    ),
                ],
                for (var i = 0; i < filtered.length; i++) ...[
                  _buildVideoRow(filtered[i], filtered),
                  if (i < filtered.length - 1)
                    Divider(
                      height: 1,
                      color: KinetikColors.outlineVariant.withValues(alpha: 0.2),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ViewToggleBtn extends StatelessWidget {
  const _ViewToggleBtn({
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? KinetikColors.surfaceHighest : Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              icon,
              size: 16,
              color: active ? KinetikColors.onSurface : KinetikColors.outline,
            ),
          ),
        ),
      ),
    );
  }
}
