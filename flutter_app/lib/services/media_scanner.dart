import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../core/types/media.dart';
import '../core/utils/format.dart';
import 'storage.dart';

final RegExp _kVideoExt = RegExp(
  r'\.(mp4|webm|mkv|mov|avi|m4v|ogv|flv|wmv|ts|m2ts)$',
  caseSensitive: false,
);
final RegExp _kAudioExt = RegExp(
  r'\.(mp3|flac|wav|m4a|ogg|aac|opus|alac|wma|aiff)$',
  caseSensitive: false,
);

MediaKind? detectMediaKindFromPath(String filePath) {
  if (_kVideoExt.hasMatch(filePath)) return MediaKind.video;
  if (_kAudioExt.hasMatch(filePath)) return MediaKind.audio;
  return null;
}

String stripExtension(String name) {
  final stripped = name
      .replaceFirst(RegExp(r'\.[^/.]+$'), '')
      .replaceAll(RegExp(r'[._]+'), ' ')
      .trim();
  return stripped.isEmpty ? name : stripped;
}

class MediaScanner {
  MediaScanner(this._storage);

  final KinetikStorage _storage;

  Future<PermissionStateValue> requestStoragePermission() async {
    if (!Platform.isAndroid) {
      return PermissionStateValue.granted;
    }
    try {
      final statuses = await [
        Permission.videos,
        Permission.audio,
        Permission.storage,
      ].request();

      final videosOk = statuses[Permission.videos]?.isGranted == true;
      final audioOk = statuses[Permission.audio]?.isGranted == true;
      final storageOk = statuses[Permission.storage]?.isGranted == true;

      if (videosOk || audioOk || storageOk) {
        return PermissionStateValue.granted;
      }
      if (statuses.values.any((s) => s.isPermanentlyDenied)) {
        return PermissionStateValue.denied;
      }
      return PermissionStateValue.denied;
    } catch (_) {
      return PermissionStateValue.denied;
    }
  }

  Future<List<MediaItem>> pickAndIngestFiles({
    bool videoOnly = false,
    bool audioOnly = false,
  }) async {
    final permission = await requestStoragePermission();
    if (permission == PermissionStateValue.denied && Platform.isAndroid) {
      return [];
    }

    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.any,
    );
    if (result == null || result.files.isEmpty) return [];

    final files = result.files
        .map((f) => f.path)
        .whereType<String>()
        .where((path) {
          final kind = detectMediaKindFromPath(path);
          if (kind == null) return false;
          if (videoOnly && kind != MediaKind.video) return false;
          if (audioOnly && kind != MediaKind.audio) return false;
          return true;
        })
        .map(File.new)
        .toList();

    return ingestLocalFiles(files);
  }

  Future<({PermissionStateValue status, String? folderPath, List<MediaItem> items})>
      pickAndScanFolder({required bool includeHidden}) async {
    final permission = await requestStoragePermission();
    if (permission == PermissionStateValue.denied && Platform.isAndroid) {
      return (status: PermissionStateValue.denied, folderPath: null, items: <MediaItem>[]);
    }

    final dirPath = await FilePicker.platform.getDirectoryPath();
    if (dirPath == null || dirPath.isEmpty) {
      return (status: permission, folderPath: null, items: <MediaItem>[]);
    }

    final items = await scanDirectoryRecursive(
      dirPath,
      includeHidden: includeHidden,
    );
    return (status: PermissionStateValue.granted, folderPath: dirPath, items: items);
  }

  Future<List<MediaItem>> scanDirectoryRecursive(
    String dirPath, {
    required bool includeHidden,
  }) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) return [];

    final files = <File>[];
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final base = p.basename(entity.path);
        if (!includeHidden && base.startsWith('.')) continue;
        if (detectMediaKindFromPath(entity.path) != null) {
          files.add(entity);
        }
      }
    } catch (_) {
      // Skip restricted system subdirectories cleanly
    }

    return ingestLocalFiles(files, folderFallback: dirPath);
  }

  Future<List<MediaItem>> ingestLocalFiles(
    List<File> files, {
    String? folderFallback,
  }) async {
    final created = <MediaItem>[];
    final thumbDir = await _storage.getThumbnailCacheDir();

    for (final file in files) {
      final kind = detectMediaKindFromPath(file.path);
      if (kind == null) continue;
      if (!await file.exists()) continue;

      final stat = await file.stat();
      final fileName = p.basename(file.path);
      final folder = p.dirname(file.path).isNotEmpty
          ? p.dirname(file.path)
          : (folderFallback ?? 'Local files');
      final id = 'loc-${file.path.hashCode.abs()}-${stat.size}';
      final ext = p.extension(fileName).replaceFirst('.', '').toUpperCase();

      String? thumbnailPath;
      if (kind == MediaKind.video && (Platform.isAndroid || Platform.isIOS)) {
        try {
          final targetPath = p.join(thumbDir.path, '$id.jpg');
          final targetFile = File(targetPath);
          if (await targetFile.exists()) {
            thumbnailPath = targetPath;
          } else {
            thumbnailPath = await VideoThumbnail.thumbnailFile(
              video: file.path,
              thumbnailPath: thumbDir.path,
              imageFormat: ImageFormat.JPEG,
              maxWidth: 480,
              quality: 80,
              timeMs: 1500,
            );
          }
        } catch (_) {
          thumbnailPath = null;
        }
      }

      created.add(
        MediaItem(
          id: id,
          kind: kind,
          title: stripExtension(fileName),
          fileName: fileName,
          folder: folder,
          path: file.path,
          sourceType: MediaSourceType.local,
          thumbnailPath: thumbnailPath,
          duration: 0,
          sizeBytes: stat.size,
          addedAt: stat.modified.millisecondsSinceEpoch,
          hidden: fileName.startsWith('.'),
          codec: ext.isEmpty ? kind.name.toUpperCase() : ext,
          artist: kind == MediaKind.audio ? 'Local artist' : null,
          album: kind == MediaKind.audio ? folderBaseName(folder) : null,
        ),
      );
    }

    return created;
  }

  /// Lazily probes duration & video dimensions via media_kit on demand (fast for large libraries).
  Future<MediaItem> probeMetadata(MediaItem item) async {
    if (item.duration > 0) return item;
    final probePlayer = Player(
      configuration: const PlayerConfiguration(
        vo: 'null',
        logLevel: MPVLogLevel.error,
      ),
    );
    try {
      await probePlayer.open(Media(item.path), play: false);
      final duration = await probePlayer.stream.duration
          .firstWhere((d) => d > Duration.zero)
          .timeout(const Duration(seconds: 4));

      final width = probePlayer.state.width;
      final height = probePlayer.state.height;
      return item.copyWith(
        duration: duration.inMilliseconds / 1000.0,
        width: width,
        height: height,
      );
    } catch (_) {
      return item;
    } finally {
      await probePlayer.dispose();
    }
  }

  MediaItem? createNetworkMediaItem(String rawUrl, {String? customTitle}) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || !['http', 'https'].contains(parsed.scheme)) {
      return null;
    }

    final seg = parsed.pathSegments.isNotEmpty ? parsed.pathSegments.last : 'stream';
    final fileName = Uri.decodeComponent(seg.isEmpty ? 'stream' : seg);
    final isAudio = _kAudioExt.hasMatch(fileName);
    final isHls = RegExp(r'\.m3u8(\?.*)?$', caseSensitive: false).hasMatch(trimmed);
    final title = (customTitle != null && customTitle.trim().isNotEmpty)
        ? customTitle.trim()
        : stripExtension(fileName);

    return MediaItem(
      id: 'url-${DateTime.now().millisecondsSinceEpoch}-${trimmed.hashCode.abs()}',
      kind: isAudio ? MediaKind.audio : MediaKind.video,
      title: title.isEmpty ? parsed.host : title,
      fileName: fileName,
      folder: isHls ? 'Live streams' : 'Network streams',
      path: trimmed,
      sourceType: MediaSourceType.url,
      duration: 0,
      sizeBytes: 0,
      addedAt: DateTime.now().millisecondsSinceEpoch,
      codec: isHls ? 'HLS Live' : (isAudio ? 'Stream' : 'Network stream'),
      artist: isAudio ? parsed.host : null,
      album: isAudio ? 'Network stream' : null,
    );
  }
}
