import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

bool get isDesktopPlatform => false;
bool get isWindowsPlatform => false;
bool get isAndroidPlatform => false;
bool get isMobilePlatform => false;

bool localFileExists(String path) => false;

Future<String?> readLocalTextFile(String path) async => null;

Future<String?> saveScreenshotBytes(String fileName, Uint8List bytes) async =>
    null;

Widget buildLocalImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  int? cacheWidth,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  return const SizedBox.shrink();
}

Future<void> initDesktopWindow() async {}

Future<void> setDesktopFullScreen(bool value) async {}

Future<void> setAppBrightness(double value) async {}

Future<void> resetAppBrightness() async {}

Future<String?> getThumbnailCacheDirPath() async => null;

Future<int> estimateLocalCacheBytes() async => 0;

Future<void> clearLocalThumbnailCache() async {}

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
  throw UnsupportedError(
    'Direct disk downloads are available in the Android and Windows apps. Use "Open in browser" in web preview.',
  );
}
