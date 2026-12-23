import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/components/artwork_frame.dart';
import '../../core/components/media_context_menu.dart';
import '../../core/components/state_views.dart';
import '../../core/theme/kinetik_theme.dart';
import '../../core/types/media.dart';
import '../../core/utils/format.dart';

const List<(AudioSubTab, String)> _subTabs = [
  (AudioSubTab.songs, 'Songs'),
  (AudioSubTab.folders, 'Folders'),
  (AudioSubTab.artists, 'Artists'),
  (AudioSubTab.albums, 'Albums'),
  (AudioSubTab.playlists, 'Playlists'),
];

class AudioScreen extends StatefulWidget {
  const AudioScreen({
    super.key,
    required this.items,
    required this.history,
    required this.playlists,
    required this.settings,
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
    required this.onCreatePlaylist,
    required this.onDeletePlaylist,
    this.currentMediaId,
  });

  final List<MediaItem> items;
  final Map<String, PlaybackHistoryEntry> history;
  final List<Playlist> playlists;
  final AppSettings settings;
  final String? currentMediaId;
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
  final VoidCallback onCreatePlaylist;
  final ValueChanged<String> onDeletePlaylist;

  @override
  State<AudioScreen> createState() => _AudioScreenState();
}

class _AudioScreenState extends State<AudioScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  AudioSubTab _subTab = AudioSubTab.songs;
  String _query = '';
  String? _selectedGroup;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<MediaItem> get _tracks => widget.items
      .where((i) =>
          i.kind == MediaKind.audio &&
          (widget.settings.showHiddenFiles || !i.hidden))
      .toList();

  List<({MediaItem item, PlaybackHistoryEntry entry})> _recentTracks(
    List<MediaItem> tracks,
  ) {
    final out = <({MediaItem item, PlaybackHistoryEntry entry})>[];
    for (final t in tracks) {
      final entry = widget.history[t.id];
      if (entry != null && entry.lastPlayedAt > 0) {
        out.add((item: t, entry: entry));
      }
    }
    out.sort((a, b) => b.entry.lastPlayedAt.compareTo(a.entry.lastPlayedAt));
    return out.take(6).toList();
  }

  List<MediaItem> _filteredTracks(List<MediaItem> tracks) {
    Iterable<MediaItem> list = tracks;
    if (_selectedGroup != null) {
      switch (_subTab) {
        case AudioSubTab.folders:
          list = tracks.where((t) => t.folder == _selectedGroup);
          break;
        case AudioSubTab.artists:
          list = tracks.where(
            (t) =>
                (t.artist?.isNotEmpty == true ? t.artist! : 'Unknown artist') ==
                _selectedGroup,
          );
          break;
        case AudioSubTab.albums:
          list = tracks.where(
            (t) =>
                (t.album?.isNotEmpty == true ? t.album! : 'Single') ==
                _selectedGroup,
          );
          break;
        case AudioSubTab.playlists:
          final pl = widget.playlists
              .where((p) => p.id == _selectedGroup)
              .firstOrNull;
          list = pl != null
              ? pl.mediaIds
                  .map((id) => widget.items.where((i) => i.id == id).firstOrNull)
                  .whereType<MediaItem>()
              : const [];
          break;
        case AudioSubTab.songs:
          break;
      }
    }

    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((t) =>
          t.title.toLowerCase().contains(q) ||
          (t.artist?.toLowerCase().contains(q) ?? false) ||
          (t.album?.toLowerCase().contains(q) ?? false));
    }
    return list.toList();
  }

  Map<String, List<MediaItem>> _groupBy(
    List<MediaItem> tracks,
    String Function(MediaItem) keyOf,
  ) {
    final map = <String, List<MediaItem>>{};
    for (final t in tracks) {
      map.putIfAbsent(keyOf(t), () => []).add(t);
    }
    return map;
  }

  Widget _buildTrackList(List<MediaItem> list) {
    final vPad = widget.settings.compactListRows ? 8.0 : 12.0;
    final showDur = MediaQuery.sizeOf(context).width >= 640;

    return Container(
      decoration: BoxDecoration(
        color: KinetikColors.surfaceLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (var i = 0; i < list.length; i++) ...[
            Builder(
              builder: (_) {
                final item = list[i];
                final active = widget.currentMediaId == item.id;
                final subParts = <String>[
                  item.artist?.isNotEmpty == true
                      ? item.artist!
                      : 'Unknown artist',
                  if (item.album?.isNotEmpty == true) item.album!,
                  if (item.codec?.isNotEmpty == true) item.codec!,
                  if (item.sampleRateHz != null && item.sampleRateHz! > 0)
                    '${(item.sampleRateHz! / 1000).toStringAsFixed(item.sampleRateHz! % 1000 == 0 ? 0 : 1)} kHz',
                ];
                return InkWell(
                  onTap: () => widget.onPlay(item, list),
                  hoverColor: KinetikColors.surfaceContainer,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: vPad),
                    child: Row(
                      children: [
                        if (widget.settings.showThumbnailsInList) ...[
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: ArtworkFrame(
                              kind: MediaKind.audio,
                              thumbnailPath: item.thumbnailPath,
                              aspectRatio: 1,
                              borderRadius: 12,
                            ),
                          ),
                          const SizedBox(width: 14),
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
                                  color: active
                                      ? KinetikColors.accent
                                      : KinetikColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subParts.join(' · '),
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
                        if (showDur) ...[
                          const SizedBox(width: 10),
                          Text(
                            formatTime(item.duration),
                            style: KinetikTheme.monoStyle(
                              size: 12,
                              color: KinetikColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                        MediaContextMenu(
                          item: item,
                          playlists: widget.playlists,
                          onPlay: () => widget.onPlay(item, list),
                          onAddToQueue: () => widget.onAddToQueue(item),
                          onMarkPlayed: () => widget.onMarkPlayed(item),
                          onMarkUnplayed: () => widget.onMarkUnplayed(item),
                          onRename: () => widget.onRename(item),
                          onInfo: () => widget.onInfo(item),
                          onDelete: () => widget.onDelete(item),
                          onShare: () => widget.onShare(item),
                          onAddToPlaylist: (pid) =>
                              widget.onAddToPlaylist(item, pid),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (i < list.length - 1)
              Divider(
                height: 1,
                color: KinetikColors.outlineVariant.withValues(alpha: 0.2),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(List<MediaItem> tracks, double screenW) {
    if (tracks.isEmpty && _subTab != AudioSubTab.playlists) {
      return EmptyState(
        title: 'No audio files in library',
        description:
            'Open local music, podcasts, or lossless recordings to play with equaliser presets.',
        actionLabel: 'Add audio files',
        onAction: widget.onOpenFiles,
      );
    }

    if (_subTab == AudioSubTab.artists && _selectedGroup == null) {
      final groups = _groupBy(
        tracks,
        (t) => t.artist?.isNotEmpty == true ? t.artist! : 'Unknown artist',
      ).entries.toList();
      return _SimpleCardGrid(
        screenW: screenW,
        children: groups.map((e) {
          return _GroupCard(
            icon: LucideIcons.user,
            title: e.key,
            subtitle: '${e.value.length} ${e.value.length == 1 ? 'track' : 'tracks'}',
            circularIcon: true,
            onTap: () => setState(() => _selectedGroup = e.key),
          );
        }).toList(),
      );
    }

    if (_subTab == AudioSubTab.albums && _selectedGroup == null) {
      final groups = _groupBy(
        tracks,
        (t) => t.album?.isNotEmpty == true ? t.album! : 'Single',
      ).entries.toList();
      final cols = screenW >= 1024
          ? 4
          : screenW >= 640
              ? 3
              : 2;
      return LayoutBuilder(
        builder: (context, constraints) {
          const gap = 20.0;
          final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: groups.map((e) {
              final first = e.value.first;
              return SizedBox(
                width: w,
                child: InkWell(
                  onTap: () => setState(() => _selectedGroup = e.key),
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArtworkFrame(
                        kind: MediaKind.audio,
                        thumbnailPath: first.thumbnailPath,
                        aspectRatio: 1,
                        borderRadius: 16,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        e.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KinetikTheme.bodyStyle(
                          size: 14,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${first.artist?.isNotEmpty == true ? first.artist! : 'Various'} · ${e.value.length} ${e.value.length == 1 ? 'track' : 'tracks'}',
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
              );
            }).toList(),
          );
        },
      );
    }

    if (_subTab == AudioSubTab.folders && _selectedGroup == null) {
      final groups = _groupBy(tracks, (t) => t.folder).entries.toList();
      return _SimpleCardGrid(
        screenW: screenW,
        children: groups.map((e) {
          final size = e.value.fold<int>(0, (s, i) => s + i.sizeBytes);
          return _GroupCard(
            icon: LucideIcons.folder,
            iconColor: KinetikColors.accent,
            title: folderBaseName(e.key),
            subtitle:
                '${e.value.length} ${e.value.length == 1 ? 'track' : 'tracks'} · ${formatBytes(size)}',
            onTap: () => setState(() => _selectedGroup = e.key),
          );
        }).toList(),
      );
    }

    if (_subTab == AudioSubTab.playlists && _selectedGroup == null) {
      if (widget.playlists.isEmpty) {
        return EmptyState(
          title: 'No playlists yet',
          description:
              'Group your favorite tracks or reference reels into custom playlists.',
          actionLabel: 'Create playlist',
          onAction: widget.onCreatePlaylist,
        );
      }
      return _SimpleCardGrid(
        screenW: screenW,
        children: widget.playlists.map((pl) {
          final count = pl.mediaIds
              .where((id) => widget.items.any((i) => i.id == id))
              .length;
          return Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _selectedGroup = pl.id),
                    borderRadius: BorderRadius.circular(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: KinetikColors.surfaceHigh,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            LucideIcons.disc3,
                            size: 20,
                            color: KinetikColors.accent,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pl.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KinetikTheme.bodyStyle(
                                  size: 14,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              if (pl.description.isNotEmpty)
                                Text(
                                  pl.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KinetikTheme.bodyStyle(
                                    size: 12,
                                    color: KinetikColors.onSurfaceVariant,
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Text(
                                '$count ${count == 1 ? 'item' : 'items'}',
                                style: KinetikTheme.bodyStyle(
                                  size: 12,
                                  color: KinetikColors.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => widget.onDeletePlaylist(pl.id),
                  tooltip: 'Delete playlist',
                  icon: const Icon(LucideIcons.trash2, size: 16),
                  color: KinetikColors.outline,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          );
        }).toList(),
      );
    }

    final filtered = _filteredTracks(tracks);
    if (filtered.isEmpty) {
      return EmptyState(
        title: 'No matching tracks',
        description: 'Try clearing your search query or picking another group.',
        actionLabel: 'Clear filter',
        onAction: () {
          _searchCtrl.clear();
          setState(() {
            _query = '';
            _selectedGroup = null;
          });
        },
      );
    }
    return _buildTrackList(filtered);
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _tracks;
    final totalBytes = tracks.fold<int>(0, (s, i) => s + i.sizeBytes);
    final recent = _recentTracks(tracks);
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 960;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top header (NO "Add audio" button; New playlist + Search bar + Category strip directly below search bar)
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
                  'Audio',
                  style: KinetikTheme.displayStyle(
                    size: isWide ? 36 : 28,
                    weight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'} · ${formatBytes(totalBytes)}',
                  style: KinetikTheme.bodyStyle(
                    size: 13.5,
                    color: KinetikColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Material(
              color: KinetikColors.surfaceHigh,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                onTap: widget.onCreatePlaylist,
                borderRadius: BorderRadius.circular(999),
                hoverColor: KinetikColors.surfaceHighest,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.listMusic,
                        size: 16,
                        color: KinetikColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'New playlist',
                        style: KinetikTheme.bodyStyle(
                          size: 13.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Search bar at top
        SizedBox(
          height: 40,
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            style: KinetikTheme.bodyStyle(size: 14),
            decoration: InputDecoration(
              hintText: 'Search tracks, artists',
              hintStyle: KinetikTheme.bodyStyle(
                size: 14,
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
                      icon: const Icon(LucideIcons.x, size: 16),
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
        const SizedBox(height: 12),

        // Categories strip directly below search bar
        Align(
          alignment: Alignment.centerLeft,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: KinetikColors.surfaceLow,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: _subTabs.map((entry) {
                  final active = _subTab == entry.$1;
                  return InkWell(
                    onTap: () => setState(() {
                      _subTab = entry.$1;
                      _selectedGroup = null;
                    }),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? KinetikColors.surfaceHighest
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        entry.$2,
                        style: KinetikTheme.bodyStyle(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: active
                              ? KinetikColors.onSurface
                              : KinetikColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),

        // Recently played row
        if (recent.isNotEmpty && _query.trim().isEmpty && _selectedGroup == null) ...[
          const SizedBox(height: 28),
          Text(
            'Recently played',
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
                    onTap: () => widget.onPlay(rec.item, tracks),
                    borderRadius: BorderRadius.circular(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ArtworkFrame(
                          kind: MediaKind.audio,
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
                          rec.item.artist?.isNotEmpty == true
                              ? rec.item.artist!
                              : 'Unknown artist',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KinetikTheme.bodyStyle(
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

        if (_selectedGroup != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Material(
              color: KinetikColors.surfaceHigh,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                onTap: () => setState(() => _selectedGroup = null),
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Back to ${_subTab.name}',
                        style: KinetikTheme.bodyStyle(
                          size: 12.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(LucideIcons.x, size: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        _buildContent(tracks, screenW),
      ],
    );
  }
}

class _SimpleCardGrid extends StatelessWidget {
  const _SimpleCardGrid({required this.screenW, required this.children});

  final double screenW;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cols = screenW >= 1024
        ? 3
        : screenW >= 640
            ? 2
            : 1;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 16.0;
        final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: children.map((c) => SizedBox(width: w, child: c)).toList(),
        );
      },
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = KinetikColors.onSurfaceVariant,
    this.circularIcon = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconColor;
  final bool circularIcon;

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
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: KinetikColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(circularIcon ? 999 : 12),
                ),
                child: Icon(icon, size: 20, color: iconColor),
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
                    const SizedBox(height: 2),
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
