import 'package:file_picker/file_picker.dart';

import '../core/types/media.dart';
import 'media_scanner_common.dart';
import 'storage.dart';

class MediaScanner {
  MediaScanner(this._storage);

  // ignore: unused_field
  final KinetikStorage _storage;

  Future<PermissionStateValue> requestStoragePermission() async =>
      PermissionStateValue.granted;

  Future<List<MediaItem>> pickAndIngestFiles({
    bool videoOnly = false,
    bool audioOnly = false,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.any,
      withReadStream: false,
    );
    if (result == null || result.files.isEmpty) return [];

    final created = <MediaItem>[];
    for (final file in result.files) {
      final kind = detectMediaKindFromPath(file.name);
      if (kind == null) continue;
      if (videoOnly && kind != MediaKind.video) continue;
      if (audioOnly && kind != MediaKind.audio) continue;

      final uriPath = file.path ?? '';
      if (uriPath.isEmpty) continue;
      final ext = file.extension?.toUpperCase() ?? kind.name.toUpperCase();
      created.add(
        MediaItem(
          id: 'web-${file.name.hashCode.abs()}-${file.size}',
          kind: kind,
          title: stripExtension(file.name),
          fileName: file.name,
          folder: 'Browser selection',
          path: uriPath,
          sourceType: MediaSourceType.local,
          duration: 0,
          sizeBytes: file.size,
          addedAt: DateTime.now().millisecondsSinceEpoch,
          codec: ext,
          artist: kind == MediaKind.audio ? 'Local file' : null,
          album: kind == MediaKind.audio ? 'Browser selection' : null,
        ),
      );
    }
    return created;
  }

  Future<({PermissionStateValue status, String? folderPath, List<MediaItem> items})>
      pickAndScanFolder({required bool includeHidden}) async {
    return (
      status: PermissionStateValue.granted,
      folderPath: null,
      items: <MediaItem>[],
    );
  }

  Future<List<MediaItem>> scanDirectoryRecursive(
    String dirPath, {
    required bool includeHidden,
  }) async =>
      [];

  Future<MediaItem> probeMetadata(MediaItem item) async => item;

  MediaItem? createNetworkMediaItem(String rawUrl, {String? customTitle}) =>
      buildNetworkMediaItem(rawUrl, customTitle: customTitle);
}
