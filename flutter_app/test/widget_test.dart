import 'package:flutter_test/flutter_test.dart';
import 'package:kinetik_player/core/utils/format.dart';
import 'package:kinetik_player/services/subtitle_parser.dart';

void main() {
  group('format helpers', () {
    test('formatTime formats mm:ss and hh:mm:ss', () {
      expect(formatTime(0), '00:00');
      expect(formatTime(65), '01:05');
      expect(formatTime(3661), '01:01:01');
      expect(formatTime(-5), '00:00');
    });

    test('formatBytes formats human-readable sizes', () {
      expect(formatBytes(0), '—');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1024), '1.0 KB');
      expect(formatBytes(15 * 1024 * 1024), '15 MB');
    });
  });

  group('subtitle parser', () {
    test('parses SRT cues and matches active cue with delay', () {
      const srt = '''
1
00:00:01,000 --> 00:00:03,500
Hello Kinetik

2
00:00:05,000 --> 00:00:07,000
<i>Second line</i>
''';
      final cues = parseSubtitleFile(srt);
      expect(cues, hasLength(2));
      expect(cues.first.text, 'Hello Kinetik');
      expect(cues.last.text, 'Second line');

      expect(findActiveCue(cues, 2.0, 0)?.text, 'Hello Kinetik');
      expect(findActiveCue(cues, 4.0, 0), isNull);
      expect(findActiveCue(cues, 3.0, 1.0)?.text, 'Hello Kinetik');
    });
  });
}
