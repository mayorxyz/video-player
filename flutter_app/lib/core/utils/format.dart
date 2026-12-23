import 'package:flutter/material.dart';

String formatTime(double seconds) {
  if (!seconds.isFinite || seconds < 0) return '00:00';
  final total = seconds.floor();
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) {
    return '${h.toString().padLeft(2, '0')}:$mm:$ss';
  }
  return '$mm:$ss';
}

String formatTimeHms(double seconds) {
  if (!seconds.isFinite || seconds < 0) return '00:00:00';
  final total = seconds.floor();
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '—';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var val = bytes.toDouble();
  var idx = 0;
  while (val >= 1024 && idx < units.length - 1) {
    val /= 1024;
    idx += 1;
  }
  final formatted = (val >= 10 || idx == 0) ? val.toStringAsFixed(0) : val.toStringAsFixed(1);
  return '$formatted ${units[idx]}';
}

String formatResolution(int? width, int? height) {
  if (width == null || height == null || width <= 0 || height <= 0) return '';
  if (height >= 2160 || width >= 3840) return '4K UHD';
  if (height >= 1440 || width >= 2560) return '1440p';
  if (height >= 1080 || width >= 1920) return '1080p';
  if (height >= 720 || width >= 1280) return '720p';
  return '$width×$height';
}

String formatRelativeDate(int timestampMs) {
  final diffMs = DateTime.now().millisecondsSinceEpoch - timestampMs;
  final mins = diffMs ~/ 60000;
  if (mins < 1) return 'Just now';
  if (mins < 60) return '${mins}m ago';
  final hours = mins ~/ 60;
  if (hours < 24) return '${hours}h ago';
  final days = hours ~/ 24;
  if (days < 30) return '${days}d ago';
  final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

String formatBitrate(int? kbps) {
  if (kbps == null || kbps <= 0) return '—';
  if (kbps >= 1000) return '${(kbps / 1000).toStringAsFixed(1)} Mbps';
  return '$kbps kbps';
}

String folderBaseName(String folderPath) {
  final normalized = folderPath.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
  if (normalized.isEmpty) return 'Library';
  final parts = normalized.split('/');
  return parts.last.isEmpty ? 'Library' : parts.last;
}

double clampDouble(double value, double min, double max) {
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

Color parseHexColor(String hex, {Color fallback = const Color(0xFFE2E2E3)}) {
  final clean = hex.replaceFirst('#', '').trim();
  if (clean.length == 6) {
    final val = int.tryParse('FF$clean', radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}
