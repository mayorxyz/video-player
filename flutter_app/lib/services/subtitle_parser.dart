import '../core/types/media.dart';

double _parseTimestamp(String raw) {
  final cleaned = raw.trim().replaceAll(',', '.');
  final parts = cleaned.split(':').map(double.tryParse).toList();
  if (parts.any((n) => n == null)) return 0;
  if (parts.length == 3) {
    return parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
  }
  if (parts.length == 2) {
    return parts[0]! * 60 + parts[1]!;
  }
  return 0;
}

List<SubtitleCue> parseSubtitleFile(String content) {
  final normalized = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final stripped = normalized.replaceFirst(RegExp(r'^WEBVTT[^\n]*\n+'), '');
  final blocks = stripped.split(RegExp(r'\n{2,}'));

  final cues = <SubtitleCue>[];
  var idCounter = 1;

  for (final block in blocks) {
    final lines = block
        .trim()
        .split('\n')
        .map((l) => l.trimRight())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.length < 2) continue;

    var timeLineIndex = 0;
    if (!lines[0].contains('-->') && lines[1].contains('-->')) {
      timeLineIndex = 1;
    }
    final timeLine = lines[timeLineIndex];
    if (!timeLine.contains('-->')) continue;

    final split = timeLine.split('-->');
    if (split.length < 2) continue;
    final start = _parseTimestamp(split[0]);
    final endToken = split[1].trim().split(RegExp(r'\s+')).first;
    final end = _parseTimestamp(endToken);

    final text = lines
        .sublist(timeLineIndex + 1)
        .join('\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .trim();

    if (text.isNotEmpty && end > start) {
      cues.add(SubtitleCue(id: idCounter++, start: start, end: end, text: text));
    }
  }

  return cues;
}

SubtitleCue? findActiveCue(
  List<SubtitleCue>? cues,
  double currentTime,
  double delaySec,
) {
  if (cues == null || cues.isEmpty) return null;
  final adjustedTime = currentTime - delaySec;
  for (final cue in cues) {
    if (adjustedTime >= cue.start && adjustedTime <= cue.end) {
      return cue;
    }
  }
  return null;
}
