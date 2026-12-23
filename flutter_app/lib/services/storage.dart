import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/types/media.dart';
import '../core/utils/platform_bridge.dart';
import 'library_presets.dart';

class KinetikStorage {
  KinetikStorage(this._prefs);

  final SharedPreferences _prefs;

  static const _kItems = 'kinetik.library.items.v1';
  static const _kHistory = 'kinetik.library.history.v1';
  static const _kPlaylists = 'kinetik.library.playlists.v1';
  static const _kSettings = 'kinetik.settings.v1';
  static const _kRecentFiles = 'kinetik.browse.recent.v1';
  static const _kSavedStreams = 'kinetik.streams.saved.v1';
  static const _kDownloadJobs = 'kinetik.downloads.jobs.v1';

  static Future<KinetikStorage> init() async {
    final prefs = await SharedPreferences.getInstance();
    return KinetikStorage(prefs);
  }

  List<MediaItem> loadLibraryItems() {
    final raw = _prefs.getString(_kItems);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => MediaItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveLibraryItems(List<MediaItem> items) async {
    final encoded = jsonEncode(items.map((i) => i.toJson()).toList());
    await _prefs.setString(_kItems, encoded);
  }

  Map<String, PlaybackHistoryEntry> loadHistory() {
    final raw = _prefs.getString(_kHistory);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map(
        (key, value) => MapEntry(
          key,
          PlaybackHistoryEntry.fromJson(value as Map<String, dynamic>),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveHistory(Map<String, PlaybackHistoryEntry> history) async {
    final encoded = jsonEncode(
      history.map((key, value) => MapEntry(key, value.toJson())),
    );
    await _prefs.setString(_kHistory, encoded);
  }

  List<Playlist> loadPlaylists() {
    final raw = _prefs.getString(_kPlaylists);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Playlist.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> savePlaylists(List<Playlist> playlists) async {
    final encoded = jsonEncode(playlists.map((p) => p.toJson()).toList());
    await _prefs.setString(_kPlaylists, encoded);
  }

  AppSettings loadSettings() {
    final raw = _prefs.getString(_kSettings);
    if (raw == null || raw.isEmpty) return kDefaultSettings;
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return kDefaultSettings;
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  List<String> loadRecentOpenedIds() {
    return _prefs.getStringList(_kRecentFiles) ?? [];
  }

  Future<void> saveRecentOpenedIds(List<String> ids) async {
    await _prefs.setStringList(_kRecentFiles, ids.take(12).toList());
  }

  List<SavedStream> loadSavedStreams() {
    final raw = _prefs.getString(_kSavedStreams);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => SavedStream.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSavedStreams(List<SavedStream> streams) async {
    await _prefs.setString(
      _kSavedStreams,
      jsonEncode(streams.map((s) => s.toJson()).toList()),
    );
  }

  List<DownloadJob> loadDownloadJobs() {
    final raw = _prefs.getString(_kDownloadJobs);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) {
        final job = DownloadJob.fromJson(e as Map<String, dynamic>);
        if (job.status == DownloadStatus.downloading) {
          return job.copyWith(
            status: DownloadStatus.cancelled,
            speedBps: 0,
            error: 'Interrupted when app closed',
          );
        }
        return job;
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveDownloadJobs(List<DownloadJob> jobs) async {
    await _prefs.setString(
      _kDownloadJobs,
      jsonEncode(jobs.map((j) => j.toJson()).toList()),
    );
  }

  Future<int> estimateCacheBytes() async {
    final total = await estimateLocalCacheBytes();
    final metaBytes = (_prefs.getString(_kItems)?.length ?? 0) +
        (_prefs.getString(_kHistory)?.length ?? 0);
    return total + metaBytes;
  }

  Future<void> clearThumbnailCache() async {
    await clearLocalThumbnailCache();
  }
}
