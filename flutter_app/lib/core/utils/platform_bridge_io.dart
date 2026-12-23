import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:window_manager/window_manager.dart';

bool get isDesktopPlatform =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;
bool get isWindowsPlatform => Platform.isWindows;
bool get isAndroidPlatform => Platform.isAndroid;
bool get isMobilePlatform => Platform.isAndroid || Platform.isIOS;

bool localFileExists(String path) {
  if (path.isEmpty) return false;
  try {
    return File(path).existsSync();
  } catch (_) {
    return false;
  }
}

Future<String?> readLocalTextFile(String path) async {
  final file = File(path);
  if (!await file.exists()) return null;
  return file.readAsString();
}

Future<String?> saveScreenshotBytes(String fileName, Uint8List bytes) async {
  final dir =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final outPath = p.join(dir.path, fileName);
  await File(outPath).writeAsBytes(bytes);
  return outPath;
}

Widget buildLocalImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  int? cacheWidth,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  return Image.file(
    File(path),
    fit: fit,
    cacheWidth: cacheWidth,
    errorBuilder: errorBuilder,
  );
}

Future<void> initDesktopWindow() async {
  if (!isDesktopPlatform) return;
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(1280, 800),
    minimumSize: Size(420, 480),
    center: true,
    backgroundColor: Color(0xFF121415),
    title: 'Kinetik Player',
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });
}

Future<void> setDesktopFullScreen(bool value) async {
  if (!isDesktopPlatform) return;
  await windowManager.setFullScreen(value);
}

Future<void> setAppBrightness(double value) async {
  if (!isMobilePlatform) return;
  await ScreenBrightness.instance
      .setApplicationScreenBrightness(value.clamp(0.1, 1.0));
}

Future<void> resetAppBrightness() async {
  if (!isMobilePlatform) return;
  await ScreenBrightness.instance.resetApplicationScreenBrightness();
}

Future<Directory> _ensureThumbnailCacheDir() async {
  final base = await getApplicationCacheDirectory();
  final dir = Directory(p.join(base.path, 'kinetik_thumbnails'));
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
}

Future<Directory> _ensureDownloadsDir() async {
  if (Platform.isWindows) {
    final dl = await getDownloadsDirectory();
    if (dl != null) {
      final dir = Directory(p.join(dl.path, 'Kinetik Player'));
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir;
    }
  }
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(docs.path, 'Downloads'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

Future<Directory> _ensureLibraryOfflineDir() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(docs.path, 'OfflineLibrary'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

Future<String?> getThumbnailCacheDirPath() async {
  final dir = await _ensureThumbnailCacheDir();
  return dir.path;
}

Future<int> estimateLocalCacheBytes() async {
  var total = 0;
  try {
    final thumbDir = await _ensureThumbnailCacheDir();
    if (await thumbDir.exists()) {
      await for (final entity in thumbDir.list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    }
  } catch (_) {
    // Ignore inaccessible cache dirs
  }
  return total;
}

Future<void> clearLocalThumbnailCache() async {
  try {
    final thumbDir = await _ensureThumbnailCacheDir();
    if (await thumbDir.exists()) {
      await thumbDir.delete(recursive: true);
    }
  } catch (_) {
    // Ignore
  }
}

class DownloadWriteOutcome {
  const DownloadWriteOutcome({
    required this.receivedBytes,
    required this.totalBytes,
    required this.contentType,
    this.savedPath,
    this.secondaryPath,
  });

  final int receivedBytes;
  final int totalBytes;
  final String contentType;
  final String? savedPath;
  final String? secondaryPath;
}

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
}

Future<DownloadWriteOutcome> streamDownloadToDisk({
  required String url,
  required String fileName,
  required bool saveToLibrary,
  required bool saveToBoth,
  required http.Client client,
  required bool Function() isCancelled,
  required void Function(
    int receivedBytes,
    int totalBytes,
    double speedBps,
    int progress,
  ) onProgress,
}) async {
  IOSink? sink;
  File? targetFile;
  final sw = Stopwatch()..start();
  var lastUpdateMs = 0;

  try {
    final request = http.Request('GET', Uri.parse(url));
    final response = await client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Server responded with ${response.statusCode} ${response.reasonPhrase ?? ''}',
      );
    }

    final totalBytes = response.contentLength ?? 0;
    final contentType = response.headers['content-type'] ?? '';
    final dir = saveToLibrary
        ? await _ensureLibraryOfflineDir()
        : await _ensureDownloadsDir();
    targetFile = File(p.join(dir.path, fileName));
    sink = targetFile.openWrite();

    var receivedBytes = 0;
    await for (final chunk in response.stream) {
      if (isCancelled()) {
        throw const DownloadCancelledException();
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
        onProgress(receivedBytes, totalBytes, speed, pct);
        lastUpdateMs = elapsedMs;
      }
    }

    await sink.flush();
    await sink.close();
    sink = null;

    String? secondaryPath;
    if (saveToBoth) {
      final libDir = await _ensureLibraryOfflineDir();
      final libCopy = File(p.join(libDir.path, fileName));
      if (libCopy.path != targetFile.path) {
        await targetFile.copy(libCopy.path);
        secondaryPath = libCopy.path;
      }
    }

    return DownloadWriteOutcome(
      receivedBytes: receivedBytes,
      totalBytes: totalBytes,
      contentType: contentType,
      savedPath: targetFile.path,
      secondaryPath: secondaryPath,
    );
  } on DownloadCancelledException {
    await sink?.close();
    if (targetFile != null && await targetFile.exists()) {
      try {
        await targetFile.delete();
      } catch (_) {}
    }
    rethrow;
  } catch (_) {
    await sink?.close();
    rethrow;
  } finally {
    sw.stop();
  }
}
