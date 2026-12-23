import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../../core/components/custom_select.dart';
import '../../core/components/state_views.dart';
import '../../core/theme/kinetik_theme.dart';
import '../../core/types/media.dart';
import '../../core/utils/format.dart';
import '../../services/media_scanner.dart';
import '../../services/storage.dart';

enum _DownloadsTab { download, stream }

const List<SelectOption<StreamCategory>> _streamTypeOptions = [
  SelectOption(
    value: StreamCategory.live,
    label: 'Live stream',
    description: 'HLS (.m3u8) or live broadcast URL',
  ),
  SelectOption(
    value: StreamCategory.vod,
    label: 'Video URL',
    description: 'Direct MP4, WebM, or MOV video',
  ),
  SelectOption(
    value: StreamCategory.audio,
    label: 'Audio stream',
    description: 'MP3, AAC, OGG, or radio stream',
  ),
];

const List<SelectOption<DownloadSaveMode>> _saveModeOptions = [
  SelectOption(
    value: DownloadSaveMode.both,
    label: 'Library & device',
    description: 'Save offline in app and Downloads folder',
  ),
  SelectOption(
    value: DownloadSaveMode.library,
    label: 'Library only',
    description: 'Store offline inside Kinetik Player',
  ),
  SelectOption(
    value: DownloadSaveMode.disk,
    label: 'Device file',
    description: 'Save directly to Downloads folder',
  ),
];

Uri? _parseHttpUri(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      !uri.hasAuthority ||
      (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }
  return uri;
}

StreamCategory _detectCategory(String url) {
  if (RegExp(r'\.m3u8(\?.*)?$', caseSensitive: false).hasMatch(url)) {
    return StreamCategory.live;
  }
  if (RegExp(r'\.(mp3|aac|ogg|opus|m4a|wav|flac)(\?.*)?$', caseSensitive: false)
      .hasMatch(url)) {
    return StreamCategory.audio;
  }
  return StreamCategory.vod;
}

String _guessFileName(Uri uri, String customTitle) {
  final rawName =
      uri.pathSegments.isNotEmpty ? Uri.decodeComponent(uri.pathSegments.last) : '';
  final hasExt = RegExp(r'\.[a-zA-Z0-9]{2,5}$').hasMatch(rawName);
  if (customTitle.trim().isNotEmpty) {
    final clean = customTitle.trim().replaceAll(RegExp(r'[\\/:*?"<>|]+'), '-');
    if (hasExt) {
      final ext = rawName.split('.').last;
      return '$clean.$ext';
    }
    return '$clean.mp4';
  }
  if (rawName.isNotEmpty && hasExt) return rawName;
  if (rawName.isNotEmpty) return '$rawName.mp4';
  return 'media-${DateTime.now().millisecondsSinceEpoch}.mp4';
}

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({
    super.key,
    required this.storage,
    required this.libraryItems,
    required this.savedStreams,
    required this.downloadJobs,
    required this.onUpdateStreams,
    required this.onUpdateDownloadJobs,
    required this.onAddMediaItem,
    required this.onPlayMedia,
    required this.onNotify,
  });

  final KinetikStorage storage;
  final List<MediaItem> libraryItems;
  final List<SavedStream> savedStreams;
  final List<DownloadJob> downloadJobs;
  final ValueChanged<List<SavedStream>> onUpdateStreams;
  final ValueChanged<List<DownloadJob>> onUpdateDownloadJobs;
  final ValueChanged<MediaItem> onAddMediaItem;
  final void Function(MediaItem item, List<MediaItem>? queue) onPlayMedia;
  final ValueChanged<String> onNotify;

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  _DownloadsTab _subTab = _DownloadsTab.stream;

  final _streamUrlCtrl = TextEditingController();
  final _streamTitleCtrl = TextEditingController();
  StreamCategory _streamCategory = StreamCategory.live;
  String? _streamError;

  final _dlUrlCtrl = TextEditingController();
  final _dlTitleCtrl = TextEditingController();
  DownloadSaveMode _saveMode = DownloadSaveMode.both;
  String? _dlError;

  final Map<String, http.Client> _activeClients = {};
  final Set<String> _cancelledIds = {};

  @override
  void dispose() {
    _streamUrlCtrl.dispose();
    _streamTitleCtrl.dispose();
    _dlUrlCtrl.dispose();
    _dlTitleCtrl.dispose();
    for (final client in _activeClients.values) {
      client.close();
    }
    super.dispose();
  }

  void _launchStream(String url, String title, StreamCategory category) {
    final kind = category == StreamCategory.audio
        ? MediaKind.audio
        : MediaKind.video;
    final media = MediaItem(
      id: 'net-${DateTime.now().millisecondsSinceEpoch}',
      kind: kind,
      title: title.isNotEmpty ? title : 'Stream',
      fileName: url.split('/').last.split('?').first,
      folder: category == StreamCategory.live ? 'Live streams' : 'Network streams',
      path: url,
      sourceType: MediaSourceType.url,
      duration: 0,
      sizeBytes: 0,
      addedAt: DateTime.now().millisecondsSinceEpoch,
      codec: category == StreamCategory.live ||
              RegExp(r'\.m3u8(\?.*)?$', caseSensitive: false).hasMatch(url)
          ? 'HLS Live'
          : null,
    );
    widget.onAddMediaItem(media);
    widget.onPlayMedia(
      media,
      [media, ...widget.libraryItems.where((i) => i.kind == kind)],
    );
  }

  void _startStream() {
    final uri = _parseHttpUri(_streamUrlCtrl.text);
    if (uri == null) {
      setState(() {
        _streamError =
            'Enter a valid HTTP or HTTPS URL (for example an .m3u8 or .mp4 link).';
      });
      return;
    }
    final rawLast =
        uri.pathSegments.isNotEmpty ? Uri.decodeComponent(uri.pathSegments.last) : '';
    final resolvedTitle = _streamTitleCtrl.text.trim().isNotEmpty
        ? _streamTitleCtrl.text.trim()
        : (rawLast.isNotEmpty ? stripExtension(rawLast) : uri.host);

    final href = uri.toString();
    final existingIdx = widget.savedStreams.indexWhere((s) => s.url == href);
    final updated = List<SavedStream>.from(widget.savedStreams);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (existingIdx >= 0) {
      updated[existingIdx] = updated[existingIdx].copyWith(
        title: resolvedTitle,
        category: _streamCategory,
        isLive: _streamCategory == StreamCategory.live,
        lastPlayedAt: now,
      );
    } else {
      updated.insert(
        0,
        SavedStream(
          id: 'str-$now',
          title: resolvedTitle,
          url: href,
          category: _streamCategory,
          isLive: _streamCategory == StreamCategory.live,
          addedAt: now,
          lastPlayedAt: now,
        ),
      );
    }
    widget.onUpdateStreams(updated);
    _launchStream(href, resolvedTitle, _streamCategory);
    _streamUrlCtrl.clear();
    _streamTitleCtrl.clear();
    setState(() => _streamError = null);
  }

  void _saveStreamOnly() {
    final uri = _parseHttpUri(_streamUrlCtrl.text);
    if (uri == null) {
      setState(() => _streamError = 'Enter a valid HTTP or HTTPS URL first.');
      return;
    }
    final href = uri.toString();
    if (widget.savedStreams.any((s) => s.url == href)) {
      widget.onNotify('Stream is already saved');
      return;
    }
    final rawLast =
        uri.pathSegments.isNotEmpty ? Uri.decodeComponent(uri.pathSegments.last) : '';
    final resolvedTitle = _streamTitleCtrl.text.trim().isNotEmpty
        ? _streamTitleCtrl.text.trim()
        : (rawLast.isNotEmpty ? stripExtension(rawLast) : uri.host);
    final now = DateTime.now().millisecondsSinceEpoch;
    widget.onUpdateStreams([
      SavedStream(
        id: 'str-$now',
        title: resolvedTitle,
        url: href,
        category: _streamCategory,
        isLive: _streamCategory == StreamCategory.live,
        addedAt: now,
      ),
      ...widget.savedStreams,
    ]);
    _streamUrlCtrl.clear();
    _streamTitleCtrl.clear();
    setState(() => _streamError = null);
    widget.onNotify('Stream saved');
  }

  void _patchJob(String id, DownloadJob Function(DownloadJob) transform) {
    final next = widget.downloadJobs
        .map((j) => j.id == id ? transform(j) : j)
        .toList();
    widget.onUpdateDownloadJobs(next);
  }

  Future<void> _runDownload(DownloadJob job) async {
    final client = http.Client();
    _activeClients[job.id] = client;
    _cancelledIds.remove(job.id);
    IOSink? sink;
    File? targetFile;
    final sw = Stopwatch()..start();
    var lastUpdateMs = 0;

    try {
      final request = http.Request('GET', Uri.parse(job.url));
      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Server responded with ${response.statusCode} ${response.reasonPhrase ?? ''}',
        );
      }

      final totalBytes = response.contentLength ?? 0;
      final contentType = response.headers['content-type'] ?? '';
      final dir = job.saveMode == DownloadSaveMode.library
          ? await widget.storage.getLibraryOfflineDir()
          : await widget.storage.getDownloadsDir();
      targetFile = File(p.join(dir.path, job.fileName));
      sink = targetFile.openWrite();

      var receivedBytes = 0;
      await for (final chunk in response.stream) {
        if (_cancelledIds.contains(job.id)) {
          throw const _DownloadCancelled();
        }
        sink.add(chunk);
        receivedBytes += chunk.length;
        final elapsedMs = sw.elapsedMilliseconds;
        if (elapsedMs - lastUpdateMs >= 160) {
          final elapsedSec = (elapsedMs / 1000.0).clamp(0.1, double.infinity);
          final speed = receivedBytes / elapsedSec;
          final pct = totalBytes > 0
              ? ((receivedBytes / totalBytes) * 100).round().clamp(0, 99)
              : 0;
          _patchJob(
            job.id,
            (j) => j.copyWith(
              receivedBytes: receivedBytes,
              totalBytes: totalBytes,
              speedBps: speed,
              progress: pct,
            ),
          );
          lastUpdateMs = elapsedMs;
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      String? secondaryPath;
      if (job.saveMode == DownloadSaveMode.both) {
        final libDir = await widget.storage.getLibraryOfflineDir();
        final libCopy = File(p.join(libDir.path, job.fileName));
        if (libCopy.path != targetFile.path) {
          await targetFile.copy(libCopy.path);
          secondaryPath = libCopy.path;
        }
      }

      final isAudio = contentType.startsWith('audio/') ||
          RegExp(r'\.(mp3|m4a|wav|ogg|opus|flac|aac)$', caseSensitive: false)
              .hasMatch(job.fileName);

      String? mediaId;
      if (job.saveMode == DownloadSaveMode.library ||
          job.saveMode == DownloadSaveMode.both) {
        mediaId = 'dl-${DateTime.now().millisecondsSinceEpoch}';
        final mediaPath = secondaryPath ?? targetFile.path;
        final item = MediaItem(
          id: mediaId,
          kind: isAudio ? MediaKind.audio : MediaKind.video,
          title: job.title,
          fileName: job.fileName,
          folder: 'Downloads',
          path: mediaPath,
          sourceType: MediaSourceType.local,
          duration: 0,
          sizeBytes: receivedBytes,
          addedAt: DateTime.now().millisecondsSinceEpoch,
          codec: job.fileName.contains('.')
              ? job.fileName.split('.').last.toUpperCase()
              : (isAudio ? 'AUDIO' : 'VIDEO'),
          artist: isAudio ? 'Downloaded' : null,
          album: isAudio ? 'Downloads' : null,
        );
        widget.onAddMediaItem(item);
      }

      _patchJob(
        job.id,
        (j) => j.copyWith(
          status: DownloadStatus.completed,
          progress: 100,
          receivedBytes: receivedBytes,
          totalBytes: receivedBytes,
          speedBps: 0,
          completedAt: DateTime.now().millisecondsSinceEpoch,
          mediaId: mediaId ?? j.mediaId,
          savedPath: targetFile?.path,
          mimeType: contentType,
          clearError: true,
        ),
      );
      widget.onNotify('Downloaded "${job.title}"');
    } on _DownloadCancelled {
      await sink?.close();
      if (targetFile != null && await targetFile.exists()) {
        try {
          await targetFile.delete();
        } catch (_) {}
      }
      _patchJob(
        job.id,
        (j) => j.copyWith(
          status: DownloadStatus.cancelled,
          speedBps: 0,
          error: 'Cancelled by user',
        ),
      );
    } catch (e) {
      await sink?.close();
      _patchJob(
        job.id,
        (j) => j.copyWith(
          status: DownloadStatus.failed,
          speedBps: 0,
          error: e.toString(),
        ),
      );
    } finally {
      _activeClients.remove(job.id);
      _cancelledIds.remove(job.id);
      client.close();
      sw.stop();
    }
  }

  void _startDownload() {
    final uri = _parseHttpUri(_dlUrlCtrl.text);
    if (uri == null) {
      setState(() => _dlError = 'Enter a valid HTTP or HTTPS direct media URL.');
      return;
    }
    if (RegExp(r'\.m3u8(\?.*)?$', caseSensitive: false).hasMatch(uri.toString())) {
      setState(() {
        _dlError =
            'HLS (.m3u8) links are live playlists — open them in the Live stream tab.';
      });
      return;
    }
    final fileName = _guessFileName(uri, _dlTitleCtrl.text);
    final title = _dlTitleCtrl.text.trim().isNotEmpty
        ? _dlTitleCtrl.text.trim()
        : stripExtension(fileName);
    final now = DateTime.now().millisecondsSinceEpoch;
    final job = DownloadJob(
      id: 'job-$now',
      url: uri.toString(),
      fileName: fileName,
      title: title,
      status: DownloadStatus.downloading,
      saveMode: _saveMode,
      progress: 0,
      receivedBytes: 0,
      totalBytes: 0,
      speedBps: 0,
      startedAt: now,
    );
    widget.onUpdateDownloadJobs([job, ...widget.downloadJobs]);
    _dlUrlCtrl.clear();
    _dlTitleCtrl.clear();
    setState(() => _dlError = null);
    unawaited(_runDownload(job));
  }

  void _cancelJob(String id) {
    _cancelledIds.add(id);
    _activeClients[id]?.close();
  }

  void _retryJob(DownloadJob job) {
    final reset = job.copyWith(
      status: DownloadStatus.downloading,
      progress: 0,
      receivedBytes: 0,
      speedBps: 0,
      clearError: true,
    );
    _patchJob(job.id, (_) => reset);
    unawaited(_runDownload(reset));
  }

  Future<void> _copyUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    widget.onNotify('Link copied');
  }

  void _playCompleted(DownloadJob job) {
    if (job.mediaId != null) {
      final found = widget.libraryItems
          .where((i) => i.id == job.mediaId)
          .firstOrNull;
      if (found != null) {
        widget.onPlayMedia(found, [found]);
        return;
      }
    }
    if (job.savedPath != null && File(job.savedPath!).existsSync()) {
      final temp = MediaItem(
        id: job.id,
        kind: (job.mimeType ?? '').startsWith('audio/')
            ? MediaKind.audio
            : MediaKind.video,
        title: job.title,
        fileName: job.fileName,
        folder: 'Downloads',
        path: job.savedPath!,
        sourceType: MediaSourceType.local,
        duration: 0,
        sizeBytes: job.totalBytes,
        addedAt: DateTime.now().millisecondsSinceEpoch,
      );
      widget.onPlayMedia(temp, [temp]);
      return;
    }
    _launchStream(job.url, job.title, _detectCategory(job.url));
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 960;
    final activeCount = widget.downloadJobs
        .where((j) => j.status == DownloadStatus.downloading)
        .length;
    final completedCount = widget.downloadJobs
        .where((j) => j.status == DownloadStatus.completed)
        .length;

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
                  'Stream & Download',
                  style: KinetikTheme.displayStyle(
                    size: isWide ? 36 : 28,
                    weight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Play live HLS or network streams and save direct video files offline',
                  style: KinetikTheme.bodyStyle(
                    size: 13.5,
                    color: KinetikColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: KinetikColors.surfaceLow,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TabChip(
                    icon: LucideIcons.radio,
                    label: 'Live stream',
                    active: _subTab == _DownloadsTab.stream,
                    onTap: () => setState(() => _subTab = _DownloadsTab.stream),
                  ),
                  _TabChip(
                    icon: LucideIcons.download,
                    label: 'Downloads',
                    badge: activeCount > 0 ? activeCount : null,
                    active: _subTab == _DownloadsTab.download,
                    onTap: () =>
                        setState(() => _subTab = _DownloadsTab.download),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        if (_subTab == _DownloadsTab.stream) ...[
          // Stream composer
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceLow,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: KinetikColors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.radio,
                        size: 18,
                        color: KinetikColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Open live stream or video URL',
                            style: KinetikTheme.displayStyle(
                              size: 16,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Supports HLS (.m3u8) live broadcasts, MP4/WebM videos, and audio streams',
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
                const SizedBox(height: 16),
                TextField(
                  controller: _streamUrlCtrl,
                  keyboardType: TextInputType.url,
                  onChanged: (v) {
                    setState(() {
                      _streamError = null;
                      if (v.trim().isNotEmpty) {
                        _streamCategory = _detectCategory(v.trim());
                      }
                    });
                  },
                  style: KinetikTheme.bodyStyle(size: 13.5),
                  decoration: _pillInputDecoration(
                    hint: 'https://example.com/live/stream.m3u8',
                    icon: LucideIcons.link2,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: screenW >= 640 ? 240 : double.infinity,
                      child: TextField(
                        controller: _streamTitleCtrl,
                        style: KinetikTheme.bodyStyle(size: 13.5),
                        decoration: _pillInputDecoration(
                          hint: 'Title (optional)',
                        ),
                      ),
                    ),
                    CustomSelect<StreamCategory>(
                      value: _streamCategory,
                      options: _streamTypeOptions,
                      large: true,
                      menuMinWidth: 230,
                      onChanged: (v) => setState(() => _streamCategory = v),
                    ),
                  ],
                ),
                if (_streamError != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.circleAlert,
                        size: 14,
                        color: KinetikColors.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _streamError!,
                          style: KinetikTheme.bodyStyle(
                            size: 12,
                            weight: FontWeight.w500,
                            color: KinetikColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _ActionPill(
                      icon: LucideIcons.play,
                      label: 'Stream now',
                      primary: true,
                      onTap: _startStream,
                    ),
                    _ActionPill(
                      label: 'Save to list',
                      onTap: _saveStreamOnly,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Saved streams',
                style: KinetikTheme.displayStyle(
                  size: 18,
                  weight: FontWeight.w700,
                ),
              ),
              if (widget.savedStreams.isNotEmpty)
                Text(
                  '${widget.savedStreams.length} saved',
                  style: KinetikTheme.monoStyle(
                    size: 12,
                    color: KinetikColors.outline,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.savedStreams.isEmpty)
            const EmptyState(
              title: 'No saved streams yet',
              description:
                  'Paste any HTTP or HTTPS live HLS (.m3u8), MP4, or radio URL above to watch live or bookmark it for later.',
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: KinetikColors.surfaceLow,
                child: Column(
                  children: [
                    for (var i = 0; i < widget.savedStreams.length; i++) ...[
                      Builder(builder: (_) {
                        final stream = widget.savedStreams[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: stream.isLive
                                          ? KinetikColors.accent
                                              .withValues(alpha: 0.15)
                                          : KinetikColors.surfaceHigh,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      LucideIcons.radio,
                                      size: 17,
                                      color: stream.isLive
                                          ? KinetikColors.accent
                                          : KinetikColors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: (screenW * 0.5).clamp(140, 480),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          stream.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: KinetikTheme.bodyStyle(
                                            size: 14,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          stream.url,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: KinetikTheme.monoStyle(
                                            size: 11.5,
                                            color: KinetikColors.outline,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _ActionPill(
                                    icon: LucideIcons.play,
                                    label: 'Play',
                                    primary: true,
                                    small: true,
                                    onTap: () {
                                      final updated = widget.savedStreams
                                          .map((s) => s.id == stream.id
                                              ? s.copyWith(
                                                  lastPlayedAt: DateTime.now()
                                                      .millisecondsSinceEpoch,
                                                )
                                              : s)
                                          .toList();
                                      widget.onUpdateStreams(updated);
                                      _launchStream(
                                        stream.url,
                                        stream.title,
                                        stream.category,
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 6),
                                  _IconChipBtn(
                                    icon: LucideIcons.copy,
                                    tooltip: 'Copy URL',
                                    onTap: () => unawaited(_copyUrl(stream.url)),
                                  ),
                                  const SizedBox(width: 6),
                                  _IconChipBtn(
                                    icon: LucideIcons.trash2,
                                    tooltip: 'Remove stream',
                                    onTap: () {
                                      widget.onUpdateStreams(
                                        widget.savedStreams
                                            .where((s) => s.id != stream.id)
                                            .toList(),
                                      );
                                      widget.onNotify('Stream removed');
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      if (i < widget.savedStreams.length - 1)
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
        ] else ...[
          // Download composer
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceLow,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: KinetikColors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.folderDown,
                        size: 18,
                        color: KinetikColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Download video or audio file',
                            style: KinetikTheme.displayStyle(
                              size: 16,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Direct native download — no browser CORS limits',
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
                const SizedBox(height: 16),
                TextField(
                  controller: _dlUrlCtrl,
                  keyboardType: TextInputType.url,
                  onChanged: (_) => setState(() => _dlError = null),
                  style: KinetikTheme.bodyStyle(size: 13.5),
                  decoration: _pillInputDecoration(
                    hint: 'https://example.com/videos/clip.mp4',
                    icon: LucideIcons.link2,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: screenW >= 640 ? 240 : double.infinity,
                      child: TextField(
                        controller: _dlTitleCtrl,
                        style: KinetikTheme.bodyStyle(size: 13.5),
                        decoration: _pillInputDecoration(
                          hint: 'File title (optional)',
                        ),
                      ),
                    ),
                    CustomSelect<DownloadSaveMode>(
                      value: _saveMode,
                      options: _saveModeOptions,
                      large: true,
                      menuMinWidth: 240,
                      onChanged: (v) => setState(() => _saveMode = v),
                    ),
                  ],
                ),
                if (_dlError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _dlError!,
                    style: KinetikTheme.bodyStyle(
                      size: 12,
                      weight: FontWeight.w500,
                      color: KinetikColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _ActionPill(
                    icon: LucideIcons.download,
                    label: 'Start download',
                    primary: true,
                    onTap: _startDownload,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Queue & history',
                style: KinetikTheme.displayStyle(
                  size: 18,
                  weight: FontWeight.w700,
                ),
              ),
              if (completedCount > 0)
                TextButton(
                  onPressed: () => widget.onUpdateDownloadJobs(
                    widget.downloadJobs
                        .where((j) => j.status != DownloadStatus.completed)
                        .toList(),
                  ),
                  child: Text(
                    'Clear completed',
                    style: KinetikTheme.bodyStyle(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: KinetikColors.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.downloadJobs.isEmpty)
            const EmptyState(
              title: 'No downloads yet',
              description:
                  'Paste a direct video or audio link above to save it to your offline library or device.',
            )
          else
            Column(
              children: widget.downloadJobs.map((job) {
                final isDownloading = job.status == DownloadStatus.downloading;
                final isDone = job.status == DownloadStatus.completed;
                final isErr = job.status == DownloadStatus.failed ||
                    job.status == DownloadStatus.cancelled;
                final statusText = isDownloading
                    ? '${formatBytes(job.receivedBytes)}${job.totalBytes > 0 ? ' / ${formatBytes(job.totalBytes)} (${job.progress}%)' : ''}${job.speedBps > 0 ? ' · ${formatBytes(job.speedBps.round())}/s' : ''}'
                    : isDone
                        ? 'Completed · ${formatBytes(job.totalBytes > 0 ? job.totalBytes : job.receivedBytes)}'
                        : (job.error ?? 'Download stopped');

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: KinetikColors.surfaceLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isDone
                                      ? KinetikColors.success
                                          .withValues(alpha: 0.15)
                                      : isDownloading
                                          ? KinetikColors.accent
                                              .withValues(alpha: 0.15)
                                          : KinetikColors.surfaceHigh,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isDone
                                      ? LucideIcons.circleCheck
                                      : isDownloading
                                          ? LucideIcons.loader
                                          : LucideIcons.circleAlert,
                                  size: 18,
                                  color: isDone
                                      ? KinetikColors.success
                                      : isDownloading
                                          ? KinetikColors.accent
                                          : KinetikColors.error,
                                ),
                              ),
                              const SizedBox(width: 12),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: (screenW * 0.5).clamp(140, 460),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      job.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: KinetikTheme.bodyStyle(
                                        size: 14,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      statusText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: KinetikTheme.monoStyle(
                                        size: 11.5,
                                        color: KinetikColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isDownloading)
                                _ActionPill(
                                  icon: LucideIcons.x,
                                  label: 'Cancel',
                                  small: true,
                                  onTap: () => _cancelJob(job.id),
                                ),
                              if (isDone)
                                _ActionPill(
                                  icon: LucideIcons.play,
                                  label: 'Play',
                                  primary: true,
                                  small: true,
                                  onTap: () => _playCompleted(job),
                                ),
                              if (isErr) ...[
                                _ActionPill(
                                  icon: LucideIcons.rotateCcw,
                                  label: 'Retry',
                                  small: true,
                                  onTap: () => _retryJob(job),
                                ),
                                const SizedBox(width: 6),
                                _IconChipBtn(
                                  icon: LucideIcons.externalLink,
                                  tooltip: 'Open in browser',
                                  onTap: () => unawaited(
                                    launchUrl(
                                      Uri.parse(job.url),
                                      mode: LaunchMode.externalApplication,
                                    ),
                                  ),
                                ),
                              ],
                              if (!isDownloading) ...[
                                const SizedBox(width: 6),
                                _IconChipBtn(
                                  icon: LucideIcons.trash2,
                                  tooltip: 'Remove download',
                                  onTap: () => widget.onUpdateDownloadJobs(
                                    widget.downloadJobs
                                        .where((j) => j.id != job.id)
                                        .toList(),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                      if (isDownloading) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: job.totalBytes > 0
                                ? (job.progress / 100.0).clamp(0.02, 1.0)
                                : null,
                            minHeight: 6,
                            backgroundColor: KinetikColors.surfaceHighest,
                            color: KinetikColors.accent,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ],
    );
  }

  InputDecoration _pillInputDecoration({
    required String hint,
    IconData? icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: KinetikTheme.bodyStyle(
        size: 13.5,
        color: KinetikColors.outline,
      ),
      filled: true,
      fillColor: KinetikColors.surfaceContainer,
      prefixIcon: icon != null
          ? Icon(icon, size: 16, color: KinetikColors.outline)
          : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: KinetikColors.accent),
      ),
    );
  }
}

class _DownloadCancelled implements Exception {
  const _DownloadCancelled();
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? KinetikColors.surfaceHighest : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active
                  ? KinetikColors.onSurface
                  : KinetikColors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: KinetikTheme.bodyStyle(
                size: 12.5,
                weight: FontWeight.w600,
                color: active
                    ? KinetikColors.onSurface
                    : KinetikColors.onSurfaceVariant,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: KinetikColors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badge',
                  style: KinetikTheme.monoStyle(
                    size: 10,
                    weight: FontWeight.w700,
                    color: KinetikColors.accentOnContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.label,
    required this.onTap,
    this.icon,
    this.primary = false,
    this.small = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool primary;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: primary ? KinetikColors.accent : KinetikColors.surfaceHigh,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: small ? 14 : 18,
            vertical: small ? 7 : 10,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: small ? 13 : 15,
                  color: primary
                      ? KinetikColors.accentOnContainer
                      : KinetikColors.onSurface,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: KinetikTheme.bodyStyle(
                  size: small ? 12 : 13.5,
                  weight: FontWeight.w600,
                  color: primary
                      ? KinetikColors.accentOnContainer
                      : KinetikColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconChipBtn extends StatelessWidget {
  const _IconChipBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: KinetikColors.surfaceHigh,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              icon,
              size: 14,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
