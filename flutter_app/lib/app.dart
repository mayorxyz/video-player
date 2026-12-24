import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' hide Playlist, SubtitleTrack;
import 'package:share_plus/share_plus.dart';

import 'core/components/dialogs.dart';
import 'core/components/navigation_shell.dart';
import 'core/theme/kinetik_theme.dart';
import 'core/types/media.dart';
import 'core/utils/platform_bridge.dart';
import 'features/audio/audio_screen.dart';
import 'features/browse/browse_screen.dart';
import 'features/downloads/downloads_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/video/video_screen.dart';
import 'player_ui/audio/audio_player_components.dart';
import 'player_ui/video/video_player_screen.dart';
import 'services/audio_engine.dart';
import 'services/media_scanner.dart';
import 'services/storage.dart';

class KinetikApp extends StatelessWidget {
  const KinetikApp({super.key, required this.storage});

  final KinetikStorage storage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kinetik Player',
      debugShowCheckedModeBanner: false,
      theme: KinetikTheme.darkTheme(),
      home: _KinetikHome(storage: storage),
    );
  }
}

class _KinetikHome extends StatefulWidget {
  const _KinetikHome({required this.storage});

  final KinetikStorage storage;

  @override
  State<_KinetikHome> createState() => _KinetikHomeState();
}

class _KinetikHomeState extends State<_KinetikHome> {
  late final MediaScanner _scanner;
  late final Player _audioPlayer;
  final List<StreamSubscription<dynamic>> _audioSubs = [];

  NavTab _activeTab = NavTab.video;
  late List<MediaItem> _items;
  late Map<String, PlaybackHistoryEntry> _history;
  late List<Playlist> _playlists;
  late AppSettings _settings;
  late List<String> _recentOpenedIds;
  late List<SavedStream> _savedStreams;
  late List<DownloadJob> _downloadJobs;

  int _cacheBytes = 0;
  bool _isScanning = false;

  // Video overlay state
  MediaItem? _activeVideo;
  List<MediaItem> _videoQueue = const [];

  // Persistent audio state
  MediaItem? _activeAudio;
  List<MediaItem> _audioQueue = const [];
  bool _audioExpanded = false;
  bool _audioPlaying = false;
  double _audioPos = 0;
  double _audioDur = 0;
  bool _audioShuffle = false;
  LoopMode _audioLoop = LoopMode.off;

  // Toast
  String? _toastMessage;
  Timer? _toastTimer;
  Timer? _audioPersistTimer;

  @override
  void initState() {
    super.initState();
    _scanner = MediaScanner(widget.storage);
    _items = widget.storage.loadLibraryItems();
    _history = widget.storage.loadHistory();
    _playlists = widget.storage.loadPlaylists();
    _settings = widget.storage.loadSettings();
    _recentOpenedIds = widget.storage.loadRecentOpenedIds();
    _savedStreams = widget.storage.loadSavedStreams();
    _downloadJobs = widget.storage.loadDownloadJobs();

    _audioPlayer = Player();
    _bindAudioStreams();
    unawaited(_refreshCacheSize());

    if (_settings.autoScanOnStart && _settings.scanFolders.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_rescanFolders(silent: true));
      });
    }
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _audioPersistTimer?.cancel();
    for (final s in _audioSubs) {
      unawaited(s.cancel());
    }
    unawaited(_audioPlayer.dispose());
    super.dispose();
  }

  void _bindAudioStreams() {
    _audioSubs.add(_audioPlayer.stream.playing.listen((playing) {
      if (mounted) setState(() => _audioPlaying = playing);
    }));
    _audioSubs.add(_audioPlayer.stream.position.listen((pos) {
      if (mounted) {
        setState(() => _audioPos = pos.inMilliseconds / 1000.0);
      }
    }));
    _audioSubs.add(_audioPlayer.stream.duration.listen((dur) {
      if (mounted) {
        final secs = dur.inMilliseconds / 1000.0;
        if (secs > 0) setState(() => _audioDur = secs);
      }
    }));
    _audioSubs.add(_audioPlayer.stream.completed.listen((done) {
      if (!mounted || !done || _activeAudio == null) return;
      if (_audioLoop == LoopMode.one) {
        unawaited(_audioPlayer.seek(Duration.zero));
        unawaited(_audioPlayer.play());
      } else {
        _playNextAudio();
      }
    }));
    _audioPersistTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      final cur = _activeAudio;
      if (cur != null && _audioPlaying && _audioDur > 0) {
        _updateHistoryPosition(cur.id, _audioPos, _audioDur);
      }
    });
  }

  Future<void> _refreshCacheSize() async {
    final bytes = await widget.storage.estimateCacheBytes();
    if (mounted) setState(() => _cacheBytes = bytes);
  }

  void _notify(String message) {
    _toastTimer?.cancel();
    setState(() => _toastMessage = message);
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  void _updateSettings(AppSettings next) {
    setState(() => _settings = next);
    unawaited(widget.storage.saveSettings(next));
    unawaited(
      KinetikAudioEngine.instance.setEq(
        _audioPlayer,
        enabled: next.eqEnabled,
        bands: next.eqBands,
        volumeNormalization: next.volumeNormalization,
      ),
    );
  }

  void _mergeItems(List<MediaItem> incoming) {
    if (incoming.isEmpty) return;
    final byPath = {for (final i in _items) i.path: i};
    var added = 0;
    for (final item in incoming) {
      if (!byPath.containsKey(item.path)) {
        byPath[item.path] = item;
        added++;
      }
    }
    final merged = byPath.values.toList()
      ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    setState(() => _items = merged);
    unawaited(widget.storage.saveLibraryItems(merged));
    unawaited(_refreshCacheSize());
    if (added > 0) {
      _notify('Added $added ${added == 1 ? 'item' : 'items'}');
      unawaited(_probeMissingMetadata(incoming));
    }
  }

  Future<void> _probeMissingMetadata(List<MediaItem> items) async {
    for (final item in items.take(25)) {
      if (item.duration > 0) continue;
      final probed = await _scanner.probeMetadata(item);
      if (!mounted) continue;
      final idx = _items.indexWhere((i) => i.id == item.id);
      if (idx == -1) continue;
      final updated = List<MediaItem>.from(_items);
      updated[idx] = probed;
      setState(() => _items = updated);
      unawaited(widget.storage.saveLibraryItems(updated));
    }
  }

  void _recordRecentOpened(String mediaId) {
    final next = [
      mediaId,
      ..._recentOpenedIds.where((id) => id != mediaId),
    ].take(12).toList();
    setState(() => _recentOpenedIds = next);
    unawaited(widget.storage.saveRecentOpenedIds(next));
  }

  void _updateHistoryPosition(
    String mediaId,
    double position,
    double duration,
  ) {
    final completed = duration > 0 && position >= duration * 0.96;
    final next = Map<String, PlaybackHistoryEntry>.from(_history);
    next[mediaId] = PlaybackHistoryEntry(
      mediaId: mediaId,
      position: position,
      duration: duration,
      lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
      completed: completed,
    );
    setState(() => _history = next);
    unawaited(widget.storage.saveHistory(next));
  }

  void _markPlayed(MediaItem item) {
    final dur = item.duration > 0 ? item.duration : 1.0;
    final next = Map<String, PlaybackHistoryEntry>.from(_history);
    next[item.id] = PlaybackHistoryEntry(
      mediaId: item.id,
      position: dur,
      duration: dur,
      lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
      completed: true,
    );
    setState(() => _history = next);
    unawaited(widget.storage.saveHistory(next));
    _notify('Marked "${item.title}" as played');
  }

  void _markUnplayed(MediaItem item) {
    final next = Map<String, PlaybackHistoryEntry>.from(_history);
    next.remove(item.id);
    setState(() => _history = next);
    unawaited(widget.storage.saveHistory(next));
    _notify('Marked "${item.title}" as not played');
  }

  void _addToQueue(MediaItem item) {
    if (item.kind == MediaKind.video) {
      if (_videoQueue.any((e) => e.id == item.id)) {
        _notify('Already in video queue');
        return;
      }
      setState(() => _videoQueue = [..._videoQueue, item]);
      _notify('Added "${item.title}" to video queue');
    } else {
      if (_audioQueue.any((e) => e.id == item.id)) {
        _notify('Already in play queue');
        return;
      }
      setState(() => _audioQueue = [..._audioQueue, item]);
      _notify('Added "${item.title}" to play queue');
    }
  }

  Future<void> _openFiles({bool videoOnly = false, bool audioOnly = false}) async {
    setState(() => _isScanning = true);
    try {
      final picked = await _scanner.pickAndIngestFiles(
        videoOnly: videoOnly,
        audioOnly: audioOnly,
      );
      if (picked.isEmpty) return;
      _mergeItems(picked);
      if (picked.length == 1) {
        _playMedia(picked.first, picked);
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _openFolderAndWatch() async {
    setState(() => _isScanning = true);
    try {
      final res = await _scanner.pickAndScanFolder(
        includeHidden: _settings.showHiddenFiles,
      );
      if (res.status != _settings.storagePermissionState) {
        _updateSettings(_settings.copyWith(storagePermissionState: res.status));
      }
      final dirPath = res.folderPath;
      if (dirPath != null && !_settings.scanFolders.contains(dirPath)) {
        _updateSettings(
          _settings.copyWith(scanFolders: [..._settings.scanFolders, dirPath]),
        );
      }
      if (res.items.isNotEmpty) {
        _mergeItems(res.items);
      } else if (dirPath != null) {
        _notify('No supported media files found in folder');
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _rescanFolders({bool silent = false}) async {
    if (_settings.scanFolders.isEmpty) {
      if (!silent) _notify('Add a watched folder first');
      return;
    }
    setState(() => _isScanning = true);
    try {
      final collected = <MediaItem>[];
      for (final dir in _settings.scanFolders) {
        collected.addAll(
          await _scanner.scanDirectoryRecursive(
            dir,
            includeHidden: _settings.showHiddenFiles,
          ),
        );
      }
      _mergeItems(collected);
      if (!silent) _notify('Library rescan complete');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _requestPermission() async {
    final status = await _scanner.requestStoragePermission();
    _updateSettings(_settings.copyWith(storagePermissionState: status));
    _notify(
      status == PermissionStateValue.granted
          ? 'Storage access granted'
          : 'Storage access denied — you can still open individual files',
    );
  }

  void _playMedia(MediaItem item, [List<MediaItem>? queue]) {
    _recordRecentOpened(item.id);
    if (item.kind == MediaKind.video) {
      // Pause background audio when starting video
      unawaited(_audioPlayer.pause());
      setState(() {
        _activeVideo = item;
        _videoQueue = (queue != null && queue.isNotEmpty)
            ? queue
            : _items.where((i) => i.kind == MediaKind.video).toList();
      });
    } else {
      final q = (queue != null && queue.isNotEmpty)
          ? queue
          : _items.where((i) => i.kind == MediaKind.audio).toList();
      setState(() {
        _activeAudio = item;
        _audioQueue = q;
        _audioPos = 0;
        _audioDur = item.duration;
      });
      unawaited(_openAudioTrack(item));
    }
  }

  Future<void> _openAudioTrack(MediaItem item) async {
    try {
      await _audioPlayer.open(Media(item.path), play: true);
      await _audioPlayer.setRate(_settings.defaultSpeed);
      await KinetikAudioEngine.instance.setEq(
        _audioPlayer,
        enabled: _settings.eqEnabled,
        bands: _settings.eqBands,
        volumeNormalization: _settings.volumeNormalization,
      );
      if (_settings.autoResume) {
        final hist = _history[item.id];
        if (hist != null &&
            !hist.completed &&
            hist.position > 2 &&
            (hist.duration <= 0 || hist.position < hist.duration - 2)) {
          await _audioPlayer.seek(
            Duration(milliseconds: (hist.position * 1000).round()),
          );
        }
      }
    } catch (_) {
      _notify('Could not play audio track');
    }
  }

  void _playNextAudio() {
    if (_activeAudio == null || _audioQueue.isEmpty) return;
    if (_audioShuffle && _audioQueue.length > 1) {
      final others =
          _audioQueue.where((e) => e.id != _activeAudio!.id).toList();
      _playMedia(others[math.Random().nextInt(others.length)], _audioQueue);
      return;
    }
    final idx = _audioQueue.indexWhere((e) => e.id == _activeAudio!.id);
    if (idx >= 0 && idx + 1 < _audioQueue.length) {
      _playMedia(_audioQueue[idx + 1], _audioQueue);
    } else if (_audioLoop == LoopMode.all || _settings.autoPlayNext) {
      _playMedia(_audioQueue.first, _audioQueue);
    } else {
      unawaited(_audioPlayer.pause());
    }
  }

  void _playPrevAudio() {
    if (_audioPos > 4) {
      unawaited(_audioPlayer.seek(Duration.zero));
      return;
    }
    if (_activeAudio == null || _audioQueue.isEmpty) return;
    final idx = _audioQueue.indexWhere((e) => e.id == _activeAudio!.id);
    if (idx > 0) {
      _playMedia(_audioQueue[idx - 1], _audioQueue);
    } else {
      _playMedia(_audioQueue.last, _audioQueue);
    }
  }

  void _showRenameDialog(MediaItem item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => RenameDialog(
        initialValue: item.title,
        onCancel: () => Navigator.of(ctx).pop(),
        onSave: (newTitle) {
          Navigator.of(ctx).pop();
          final updated = _items
              .map((i) => i.id == item.id ? i.copyWith(title: newTitle) : i)
              .toList();
          setState(() {
            _items = updated;
            if (_activeVideo?.id == item.id) {
              _activeVideo = _activeVideo!.copyWith(title: newTitle);
            }
            if (_activeAudio?.id == item.id) {
              _activeAudio = _activeAudio!.copyWith(title: newTitle);
            }
          });
          unawaited(widget.storage.saveLibraryItems(updated));
          _notify('Renamed to "$newTitle"');
        },
      ),
    );
  }

  void _showInfoDialog(MediaItem item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => MediaInfoDialog(
        item: item,
        onClose: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _showDeleteDialog(MediaItem item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => ConfirmDialog(
        title: 'Remove from library?',
        description:
            'Remove "${item.title}" from Kinetik Player? The original file on your device will not be deleted.',
        confirmLabel: 'Remove',
        onCancel: () => Navigator.of(ctx).pop(),
        onConfirm: () {
          Navigator.of(ctx).pop();
          final updated = _items.where((i) => i.id != item.id).toList();
          final nextHist = Map<String, PlaybackHistoryEntry>.from(_history)
            ..remove(item.id);
          setState(() {
            _items = updated;
            _history = nextHist;
            if (_activeAudio?.id == item.id) {
              unawaited(_audioPlayer.stop());
              _activeAudio = null;
              _audioExpanded = false;
            }
          });
          unawaited(widget.storage.saveLibraryItems(updated));
          unawaited(widget.storage.saveHistory(nextHist));
          _notify('Removed "${item.title}"');
        },
      ),
    );
  }

  Future<void> _shareItem(MediaItem item) async {
    try {
      if (item.sourceType == MediaSourceType.url) {
        await SharePlus.instance.share(
          ShareParams(text: item.path, subject: item.title),
        );
      } else if (localFileExists(item.path)) {
        await SharePlus.instance.share(
          ShareParams(files: [XFile(item.path)], text: item.title),
        );
      } else {
        await SharePlus.instance.share(
          ShareParams(text: '${item.title}\n${item.path}'),
        );
      }
    } catch (_) {
      _notify('Sharing unavailable on this device');
    }
  }

  void _showNetworkUrlDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => NetworkUrlDialog(
        onCancel: () => Navigator.of(ctx).pop(),
        onOpenUrl: (url, title) {
          Navigator.of(ctx).pop();
          final isAudio = RegExp(
            r'\.(mp3|aac|ogg|opus|m4a|wav|flac)(\?.*)?$',
            caseSensitive: false,
          ).hasMatch(url);
          final item = MediaItem(
            id: 'net-${DateTime.now().millisecondsSinceEpoch}',
            kind: isAudio ? MediaKind.audio : MediaKind.video,
            title: title ?? url.split('/').last.split('?').first,
            fileName: url.split('/').last.split('?').first,
            folder: 'Network streams',
            path: url,
            sourceType: MediaSourceType.url,
            duration: 0,
            sizeBytes: 0,
            addedAt: DateTime.now().millisecondsSinceEpoch,
          );
          _mergeItems([item]);
          _playMedia(item, [item]);
        },
      ),
    );
  }

  void _showCreatePlaylistDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => CreatePlaylistDialog(
        onCancel: () => Navigator.of(ctx).pop(),
        onCreate: (name, desc) {
          Navigator.of(ctx).pop();
          final now = DateTime.now().millisecondsSinceEpoch;
          final pl = Playlist(
            id: 'pl-$now',
            name: name,
            description: desc,
            mediaIds: const [],
            createdAt: now,
            updatedAt: now,
          );
          final next = [pl, ..._playlists];
          setState(() => _playlists = next);
          unawaited(widget.storage.savePlaylists(next));
          _notify('Created playlist "$name"');
        },
      ),
    );
  }

  void _addToPlaylist(MediaItem item, String playlistId) {
    final next = _playlists.map((pl) {
      if (pl.id != playlistId) return pl;
      if (pl.mediaIds.contains(item.id)) return pl;
      return pl.copyWith(
        mediaIds: [...pl.mediaIds, item.id],
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }).toList();
    setState(() => _playlists = next);
    unawaited(widget.storage.savePlaylists(next));
    _notify('Added to playlist');
  }

  void _deletePlaylist(String playlistId) {
    final next = _playlists.where((p) => p.id != playlistId).toList();
    setState(() => _playlists = next);
    unawaited(widget.storage.savePlaylists(next));
    _notify('Playlist deleted');
  }

  void _addExternalSubtitle(String mediaId, SubtitleTrack track) {
    final updated = _items.map((i) {
      if (i.id != mediaId) return i;
      return i.copyWith(subtitles: [...i.subtitles, track]);
    }).toList();
    setState(() {
      _items = updated;
      if (_activeVideo?.id == mediaId) {
        _activeVideo = _activeVideo!.copyWith(
          subtitles: [..._activeVideo!.subtitles, track],
        );
      }
    });
    unawaited(widget.storage.saveLibraryItems(updated));
  }

  Widget _buildActiveScreen() {
    switch (_activeTab) {
      case NavTab.video:
        return VideoScreen(
          items: _items,
          history: _history,
          playlists: _playlists,
          settings: _settings,
          isScanning: _isScanning,
          onPlay: _playMedia,
          onOpenFiles: () => unawaited(_openFiles(videoOnly: true)),
          onAddToQueue: _addToQueue,
          onMarkPlayed: _markPlayed,
          onMarkUnplayed: _markUnplayed,
          onRename: _showRenameDialog,
          onInfo: _showInfoDialog,
          onDelete: _showDeleteDialog,
          onShare: (item) => unawaited(_shareItem(item)),
          onAddToPlaylist: _addToPlaylist,
        );
      case NavTab.audio:
        return AudioScreen(
          items: _items,
          history: _history,
          playlists: _playlists,
          settings: _settings,
          currentMediaId: _activeAudio?.id,
          onPlay: _playMedia,
          onOpenFiles: () => unawaited(_openFiles(audioOnly: true)),
          onAddToQueue: _addToQueue,
          onMarkPlayed: _markPlayed,
          onMarkUnplayed: _markUnplayed,
          onRename: _showRenameDialog,
          onInfo: _showInfoDialog,
          onDelete: _showDeleteDialog,
          onShare: (item) => unawaited(_shareItem(item)),
          onAddToPlaylist: _addToPlaylist,
          onCreatePlaylist: _showCreatePlaylistDialog,
          onDeletePlaylist: _deletePlaylist,
        );
      case NavTab.downloads:
        return DownloadsScreen(
          storage: widget.storage,
          libraryItems: _items,
          savedStreams: _savedStreams,
          downloadJobs: _downloadJobs,
          onUpdateStreams: (next) {
            setState(() => _savedStreams = next);
            unawaited(widget.storage.saveSavedStreams(next));
          },
          onUpdateDownloadJobs: (next) {
            setState(() => _downloadJobs = next);
            unawaited(widget.storage.saveDownloadJobs(next));
          },
          onAddMediaItem: (item) => _mergeItems([item]),
          onPlayMedia: _playMedia,
          onNotify: _notify,
        );
      case NavTab.browse:
        return BrowseScreen(
          items: _items,
          recentOpenedIds: _recentOpenedIds,
          settings: _settings,
          onToggleHidden: () => _updateSettings(
            _settings.copyWith(showHiddenFiles: !_settings.showHiddenFiles),
          ),
          onOpenFiles: () => unawaited(_openFiles()),
          onOpenFolder: () => unawaited(_openFolderAndWatch()),
          onOpenNetworkUrl: _showNetworkUrlDialog,
          onPlayMedia: (item) => _playMedia(item),
          onRequestStoragePermission: () => unawaited(_requestPermission()),
        );
      case NavTab.settings:
        return SettingsScreen(
          settings: _settings,
          cacheBytes: _cacheBytes,
          historyCount: _history.length,
          onUpdateSettings: _updateSettings,
          onRescan: () => unawaited(_rescanFolders()),
          onClearHistory: () {
            setState(() => _history = {});
            unawaited(widget.storage.saveHistory({}));
            _notify('Playback history cleared');
          },
          onClearCache: () async {
            await widget.storage.clearThumbnailCache();
            await _refreshCacheSize();
            _notify('Thumbnail cache cleared');
          },
          onAddScanFolder: () => unawaited(_openFolderAndWatch()),
          onRequestPermission: () => unawaited(_requestPermission()),
          onClearLibrary: () {
            showDialog<void>(
              context: context,
              builder: (ctx) => ConfirmDialog(
                title: 'Reset library index?',
                description:
                    'Clear all indexed entries from Kinetik Player? Your actual media files remain untouched on disk.',
                confirmLabel: 'Reset',
                onCancel: () => Navigator.of(ctx).pop(),
                onConfirm: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _items = [];
                    _history = {};
                  });
                  unawaited(widget.storage.saveLibraryItems([]));
                  unawaited(widget.storage.saveHistory({}));
                  _notify('Library index cleared');
                },
              ),
            );
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeAudio = _activeAudio;
    final activeVideo = _activeVideo;
    final showMini = activeAudio != null && !_audioExpanded && activeVideo == null;

    return Stack(
      children: [
        NavigationShell(
          activeTab: _activeTab,
          onSelectTab: (t) => setState(() => _activeTab = t),
          onOpenFiles: () => unawaited(_openFiles()),
          miniPlayer: showMini
              ? MiniAudioPlayer(
                  item: activeAudio,
                  isPlaying: _audioPlaying,
                  currentTime: _audioPos,
                  duration: _audioDur,
                  onTogglePlay: () {
                    if (_audioPlaying) {
                      unawaited(_audioPlayer.pause());
                    } else {
                      unawaited(_audioPlayer.play());
                    }
                  },
                  onNext: _playNextAudio,
                  onExpand: () => setState(() => _audioExpanded = true),
                  onClose: () {
                    unawaited(_audioPlayer.stop());
                    setState(() {
                      _activeAudio = null;
                      _audioExpanded = false;
                    });
                  },
                )
              : null,
          child: _buildActiveScreen(),
        ),

        // Full audio player overlay
        if (activeAudio != null && _audioExpanded && activeVideo == null)
          Positioned.fill(
            child: FullAudioPlayer(
              item: activeAudio,
              queue: _audioQueue,
              isPlaying: _audioPlaying,
              currentTime: _audioPos,
              duration: _audioDur,
              shuffle: _audioShuffle,
              loopMode: _audioLoop,
              onTogglePlay: () {
                if (_audioPlaying) {
                  unawaited(_audioPlayer.pause());
                } else {
                  unawaited(_audioPlayer.play());
                }
              },
              onSeek: (sec) => unawaited(
                _audioPlayer.seek(Duration(milliseconds: (sec * 1000).round())),
              ),
              onPrev: _playPrevAudio,
              onNext: _playNextAudio,
              onToggleShuffle: () =>
                  setState(() => _audioShuffle = !_audioShuffle),
              onCycleLoop: () {
                const order = LoopMode.values;
                setState(
                  () => _audioLoop =
                      order[(order.indexOf(_audioLoop) + 1) % order.length],
                );
              },
              onSelectTrack: (track) => _playMedia(track, _audioQueue),
              onCollapse: () => setState(() => _audioExpanded = false),
            ),
          ),

        // Video player overlay
        if (activeVideo != null)
          Positioned.fill(
            child: VideoPlayerScreen(
              item: activeVideo,
              queue: _videoQueue,
              initialPosition: _settings.autoResume &&
                      _history[activeVideo.id]?.completed != true
                  ? (_history[activeVideo.id]?.position ?? 0)
                  : 0,
              settings: _settings,
              onUpdatePosition: _updateHistoryPosition,
              onSelectMedia: (next) => _playMedia(next, _videoQueue),
              onAddExternalSubtitle: _addExternalSubtitle,
              onUpdateSettings: _updateSettings,
              onClose: () => setState(() => _activeVideo = null),
              onNotify: _notify,
            ),
          ),

        // Toast banner (clamped cleanly inside screen)
        if (_toastMessage != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 84,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: KinetikColors.surfaceHigh.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Text(
                    _toastMessage!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: KinetikTheme.bodyStyle(
                      size: 13,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
