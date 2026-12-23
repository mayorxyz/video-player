import '../core/types/media.dart';

final RegExp kVideoExt = RegExp(
  r'\.(mp4|webm|mkv|mov|avi|m4v|ogv|flv|wmv|ts|m2ts)$',
  caseSensitive: false,
);
final RegExp kAudioExt = RegExp(
  r'\.(mp3|flac|wav|m4a|ogg|aac|opus|alac|wma|aiff)$',
  caseSensitive: false,
);

MediaKind? detectMediaKindFromPath(String filePath) {
  if (kVideoExt.hasMatch(filePath)) return MediaKind.video;
  if (kAudioExt.hasMatch(filePath)) return MediaKind.audio;
  return null;
}

String stripExtension(String name) {
  final stripped = name
      .replaceFirst(RegExp(r'\.[^/.]+$'), '')
      .replaceAll(RegExp(r'[._]+'), ' ')
      .trim();
  return stripped.isEmpty ? name : stripped;
}

MediaItem? buildNetworkMediaItem(String rawUrl, {String? customTitle}) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return null;
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || !['http', 'https'].contains(parsed.scheme)) {
    return null;
  }

  final seg = parsed.pathSegments.isNotEmpty ? parsed.pathSegments.last : 'stream';
  final fileName = Uri.decodeComponent(seg.isEmpty ? 'stream' : seg);
  final isAudio = kAudioExt.hasMatch(fileName);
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
