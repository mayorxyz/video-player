import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail.dart';
import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail_platform_interface.dart';

import '../core/types/media.dart';
import '../core/utils/format.dart';
import '../core/utils/platform_bridge.dart';
import 'media_scanner_common.dart';
import 'storage.dart';

class MediaScanner {
  MediaScanner(this._storage);

  // ignore: unused_field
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
    final thumbDirPath = await getThumbnailCacheDirPath();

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
      if (kind == MediaKind.video &&
          thumbDirPath != null &&
          (Platform.isAndroid || Platform.isIOS || Platform.isWindows)) {
        try {
          final targetPath = p.join(thumbDirPath, '$id.jpg');
          final targetFile = File(targetPath);
          if (await targetFile.exists()) {
            thumbnailPath = targetPath;
          } else {
            final ok = await FcNativeVideoThumbnail().saveThumbnailToFile(
              srcFile: file.path,
              destFile: targetPath,
              width: 480,
              height: Platform.isWindows ? 480 : 270,
              format: 'jpeg',
              quality: 80,
              at: Platform.isWindows
                  ? null
                  : FcVideoThumbnailTime(
                      1500,
                      FcVideoThumbnailTimeUnit.milliseconds,
                    ),
            );
            if (ok && await targetFile.exists()) {
              thumbnailPath = targetPath;
            }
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

  MediaItem? createNetworkMediaItem(String rawUrl, {String? customTitle}) =>
      buildNetworkMediaItem(rawUrl, customTitle: customTitle);
}
