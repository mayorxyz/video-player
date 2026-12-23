enum NavTab { video, audio, downloads, browse, settings }

enum MediaKind { video, audio }

enum AspectRatioMode { fit, fill, ratio16x9, ratio4x3, ratio21x9 }

extension AspectRatioModeX on AspectRatioMode {
  String get label {
    switch (this) {
      case AspectRatioMode.fit:
        return 'FIT';
      case AspectRatioMode.fill:
        return 'FILL';
      case AspectRatioMode.ratio16x9:
        return '16:9';
      case AspectRatioMode.ratio4x3:
        return '4:3';
      case AspectRatioMode.ratio21x9:
        return '21:9';
    }
  }
}

enum LoopMode { off, all, one }

enum SortOption { date, title, duration, size }

enum ViewMode { grid, list }

enum AudioSubTab { songs, folders, artists, albums, playlists }

enum MediaSourceType { local, url }

enum SubtitleSize { small, medium, large }

enum PermissionStateValue { prompt, granted, denied }

enum StreamCategory { live, vod, audio }

enum DownloadStatus { downloading, completed, failed, cancelled }

enum DownloadSaveMode { both, library, disk }

class SubtitleCue {
  const SubtitleCue({
    required this.id,
    required this.start,
    required this.end,
    required this.text,
  });

  final int id;
  final double start; // seconds
  final double end; // seconds
  final String text;

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': start,
        'end': end,
        'text': text,
      };

  factory SubtitleCue.fromJson(Map<String, dynamic> json) => SubtitleCue(
        id: (json['id'] as num?)?.toInt() ?? 0,
        start: (json['start'] as num?)?.toDouble() ?? 0,
        end: (json['end'] as num?)?.toDouble() ?? 0,
        text: json['text'] as String? ?? '',
      );
}

class SubtitleTrack {
  const SubtitleTrack({
    required this.id,
    required this.label,
    required this.language,
    required this.cues,
    this.external = false,
    this.filePath,
  });

  final String id;
  final String label;
  final String language;
  final List<SubtitleCue> cues;
  final bool external;
  final String? filePath;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'language': language,
        'cues': cues.map((c) => c.toJson()).toList(),
        'external': external,
        if (filePath != null) 'filePath': filePath,
      };

  factory SubtitleTrack.fromJson(Map<String, dynamic> json) => SubtitleTrack(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? 'Subtitle',
        language: json['language'] as String? ?? 'und',
        cues: ((json['cues'] as List<dynamic>?) ?? const [])
            .map((e) => SubtitleCue.fromJson(e as Map<String, dynamic>))
            .toList(),
        external: json['external'] as bool? ?? false,
        filePath: json['filePath'] as String?,
      );
}

class AudioTrackMeta {
  const AudioTrackMeta({
    required this.id,
    required this.label,
    required this.language,
    required this.codec,
    required this.channels,
  });

  final String id;
  final String label;
  final String language;
  final String codec;
  final String channels;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'language': language,
        'codec': codec,
        'channels': channels,
      };

  factory AudioTrackMeta.fromJson(Map<String, dynamic> json) => AudioTrackMeta(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? 'Audio',
        language: json['language'] as String? ?? 'und',
        codec: json['codec'] as String? ?? 'Auto',
        channels: json['channels'] as String? ?? 'Stereo',
      );
}

class MediaItem {
  const MediaItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.fileName,
    required this.folder,
    required this.path,
    required this.sourceType,
    required this.duration,
    required this.sizeBytes,
    required this.addedAt,
    this.thumbnailPath,
    this.hidden = false,
    this.width,
    this.height,
    this.codec,
    this.fps,
    this.bitrateKbps,
    this.artist,
    this.album,
    this.year,
    this.sampleRateHz,
    this.subtitles = const [],
    this.audioTracks = const [],
  });

  final String id;
  final MediaKind kind;
  final String title;
  final String fileName;
  final String folder;
  final String path; // Local absolute file path or remote http(s) URL
  final MediaSourceType sourceType;
  final String? thumbnailPath;
  final double duration; // seconds
  final int sizeBytes;
  final int addedAt; // epoch ms
  final bool hidden;
  final int? width;
  final int? height;
  final String? codec;
  final double? fps;
  final int? bitrateKbps;
  final String? artist;
  final String? album;
  final int? year;
  final int? sampleRateHz;
  final List<SubtitleTrack> subtitles;
  final List<AudioTrackMeta> audioTracks;

  MediaItem copyWith({
    String? title,
    String? thumbnailPath,
    double? duration,
    int? width,
    int? height,
    String? codec,
    double? fps,
    int? bitrateKbps,
    String? artist,
    String? album,
    int? year,
    int? sampleRateHz,
    List<SubtitleTrack>? subtitles,
    List<AudioTrackMeta>? audioTracks,
  }) {
    return MediaItem(
      id: id,
      kind: kind,
      title: title ?? this.title,
      fileName: fileName,
      folder: folder,
      path: path,
      sourceType: sourceType,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      duration: duration ?? this.duration,
      sizeBytes: sizeBytes,
      addedAt: addedAt,
      hidden: hidden,
      width: width ?? this.width,
      height: height ?? this.height,
      codec: codec ?? this.codec,
      fps: fps ?? this.fps,
      bitrateKbps: bitrateKbps ?? this.bitrateKbps,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      year: year ?? this.year,
      sampleRateHz: sampleRateHz ?? this.sampleRateHz,
      subtitles: subtitles ?? this.subtitles,
      audioTracks: audioTracks ?? this.audioTracks,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'fileName': fileName,
        'folder': folder,
        'path': path,
        'sourceType': sourceType.name,
        if (thumbnailPath != null) 'thumbnailPath': thumbnailPath,
        'duration': duration,
        'sizeBytes': sizeBytes,
        'addedAt': addedAt,
        'hidden': hidden,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
        if (codec != null) 'codec': codec,
        if (fps != null) 'fps': fps,
        if (bitrateKbps != null) 'bitrateKbps': bitrateKbps,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        if (year != null) 'year': year,
        if (sampleRateHz != null) 'sampleRateHz': sampleRateHz,
        'subtitles': subtitles.map((s) => s.toJson()).toList(),
        'audioTracks': audioTracks.map((a) => a.toJson()).toList(),
      };

  factory MediaItem.fromJson(Map<String, dynamic> json) => MediaItem(
        id: json['id'] as String? ?? '',
        kind: (json['kind'] as String?) == 'audio' ? MediaKind.audio : MediaKind.video,
        title: json['title'] as String? ?? 'Untitled',
        fileName: json['fileName'] as String? ?? '',
        folder: json['folder'] as String? ?? 'Library',
        path: json['path'] as String? ?? '',
        sourceType: (json['sourceType'] as String?) == 'url'
            ? MediaSourceType.url
            : MediaSourceType.local,
        thumbnailPath: json['thumbnailPath'] as String?,
        duration: (json['duration'] as num?)?.toDouble() ?? 0,
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        addedAt: (json['addedAt'] as num?)?.toInt() ?? 0,
        hidden: json['hidden'] as bool? ?? false,
        width: (json['width'] as num?)?.toInt(),
        height: (json['height'] as num?)?.toInt(),
        codec: json['codec'] as String?,
        fps: (json['fps'] as num?)?.toDouble(),
        bitrateKbps: (json['bitrateKbps'] as num?)?.toInt(),
        artist: json['artist'] as String?,
        album: json['album'] as String?,
        year: (json['year'] as num?)?.toInt(),
        sampleRateHz: (json['sampleRateHz'] as num?)?.toInt(),
        subtitles: ((json['subtitles'] as List<dynamic>?) ?? const [])
            .map((e) => SubtitleTrack.fromJson(e as Map<String, dynamic>))
            .toList(),
        audioTracks: ((json['audioTracks'] as List<dynamic>?) ?? const [])
            .map((e) => AudioTrackMeta.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class PlaybackHistoryEntry {
  const PlaybackHistoryEntry({
    required this.mediaId,
    required this.position,
    required this.duration,
    required this.lastPlayedAt,
    required this.completed,
  });

  final String mediaId;
  final double position;
  final double duration;
  final int lastPlayedAt;
  final bool completed;

  Map<String, dynamic> toJson() => {
        'mediaId': mediaId,
        'position': position,
        'duration': duration,
        'lastPlayedAt': lastPlayedAt,
        'completed': completed,
      };

  factory PlaybackHistoryEntry.fromJson(Map<String, dynamic> json) =>
      PlaybackHistoryEntry(
        mediaId: json['mediaId'] as String? ?? '',
        position: (json['position'] as num?)?.toDouble() ?? 0,
        duration: (json['duration'] as num?)?.toDouble() ?? 0,
        lastPlayedAt: (json['lastPlayedAt'] as num?)?.toInt() ?? 0,
        completed: json['completed'] as bool? ?? false,
      );
}

class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.description,
    required this.mediaIds,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final List<String> mediaIds;
  final int createdAt;
  final int updatedAt;

  Playlist copyWith({
    String? name,
    String? description,
    List<String>? mediaIds,
    int? updatedAt,
  }) =>
      Playlist(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        mediaIds: mediaIds ?? this.mediaIds,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'mediaIds': mediaIds,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Playlist',
        description: json['description'] as String? ?? '',
        mediaIds: ((json['mediaIds'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class BrowseEntry {
  const BrowseEntry({
    required this.id,
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.modifiedAt,
    this.sizeBytes,
    this.hidden = false,
    this.kind,
    this.mediaId,
    this.children = const [],
  });

  final String id;
  final String name;
  final String path;
  final bool isDirectory;
  final int? sizeBytes;
  final int modifiedAt;
  final bool hidden;
  final MediaKind? kind;
  final String? mediaId;
  final List<BrowseEntry> children;
}

class EqualiserPreset {
  const EqualiserPreset({
    required this.id,
    required this.name,
    required this.bands,
  });

  final String id;
  final String name;
  final List<double> bands; // 5 bands: 60, 230, 910, 3600, 14000 Hz
}

class AppSettings {
  const AppSettings({
    this.defaultSpeed = 1.0,
    this.autoResume = true,
    this.skipSeconds = 10,
    this.autoPlayNext = true,
    this.hardwareAcceleration = true,
    this.subtitleEnabled = true,
    this.subtitleSize = SubtitleSize.medium,
    this.subtitleDelaySec = 0.0,
    this.subtitleBackgroundOpacity = 0.72,
    this.subtitleColorHex = '#E2E2E3',
    this.eqEnabled = false,
    this.eqPresetId = 'flat',
    this.eqBands = const [0, 0, 0, 0, 0],
    this.volumeNormalization = false,
    this.scanFolders = const [],
    this.showHiddenFiles = false,
    this.autoScanOnStart = true,
    this.touchGesturesEnabled = true,
    this.doubleTapSkipSec = 10,
    this.mouseWheelVolumeStep = 5,
    this.compactListRows = false,
    this.showThumbnailsInList = true,
    this.storagePermissionState = PermissionStateValue.prompt,
    this.mediaNotificationsEnabled = true,
  });

  final double defaultSpeed;
  final bool autoResume;
  final int skipSeconds;
  final bool autoPlayNext;
  final bool hardwareAcceleration;
  final bool subtitleEnabled;
  final SubtitleSize subtitleSize;
  final double subtitleDelaySec;
  final double subtitleBackgroundOpacity;
  final String subtitleColorHex;
  final bool eqEnabled;
  final String eqPresetId;
  final List<double> eqBands;
  final bool volumeNormalization;
  final List<String> scanFolders;
  final bool showHiddenFiles;
  final bool autoScanOnStart;
  final bool touchGesturesEnabled;
  final int doubleTapSkipSec;
  final int mouseWheelVolumeStep;
  final bool compactListRows;
  final bool showThumbnailsInList;
  final PermissionStateValue storagePermissionState;
  final bool mediaNotificationsEnabled;

  AppSettings copyWith({
    double? defaultSpeed,
    bool? autoResume,
    int? skipSeconds,
    bool? autoPlayNext,
    bool? hardwareAcceleration,
    bool? subtitleEnabled,
    SubtitleSize? subtitleSize,
    double? subtitleDelaySec,
    double? subtitleBackgroundOpacity,
    String? subtitleColorHex,
    bool? eqEnabled,
    String? eqPresetId,
    List<double>? eqBands,
    bool? volumeNormalization,
    List<String>? scanFolders,
    bool? showHiddenFiles,
    bool? autoScanOnStart,
    bool? touchGesturesEnabled,
    int? doubleTapSkipSec,
    int? mouseWheelVolumeStep,
    bool? compactListRows,
    bool? showThumbnailsInList,
    PermissionStateValue? storagePermissionState,
    bool? mediaNotificationsEnabled,
  }) =>
      AppSettings(
        defaultSpeed: defaultSpeed ?? this.defaultSpeed,
        autoResume: autoResume ?? this.autoResume,
        skipSeconds: skipSeconds ?? this.skipSeconds,
        autoPlayNext: autoPlayNext ?? this.autoPlayNext,
        hardwareAcceleration: hardwareAcceleration ?? this.hardwareAcceleration,
        subtitleEnabled: subtitleEnabled ?? this.subtitleEnabled,
        subtitleSize: subtitleSize ?? this.subtitleSize,
        subtitleDelaySec: subtitleDelaySec ?? this.subtitleDelaySec,
        subtitleBackgroundOpacity:
            subtitleBackgroundOpacity ?? this.subtitleBackgroundOpacity,
        subtitleColorHex: subtitleColorHex ?? this.subtitleColorHex,
        eqEnabled: eqEnabled ?? this.eqEnabled,
        eqPresetId: eqPresetId ?? this.eqPresetId,
        eqBands: eqBands ?? this.eqBands,
        volumeNormalization: volumeNormalization ?? this.volumeNormalization,
        scanFolders: scanFolders ?? this.scanFolders,
        showHiddenFiles: showHiddenFiles ?? this.showHiddenFiles,
        autoScanOnStart: autoScanOnStart ?? this.autoScanOnStart,
        touchGesturesEnabled: touchGesturesEnabled ?? this.touchGesturesEnabled,
        doubleTapSkipSec: doubleTapSkipSec ?? this.doubleTapSkipSec,
        mouseWheelVolumeStep: mouseWheelVolumeStep ?? this.mouseWheelVolumeStep,
        compactListRows: compactListRows ?? this.compactListRows,
        showThumbnailsInList: showThumbnailsInList ?? this.showThumbnailsInList,
        storagePermissionState:
            storagePermissionState ?? this.storagePermissionState,
        mediaNotificationsEnabled:
            mediaNotificationsEnabled ?? this.mediaNotificationsEnabled,
      );

  Map<String, dynamic> toJson() => {
        'defaultSpeed': defaultSpeed,
        'autoResume': autoResume,
        'skipSeconds': skipSeconds,
        'autoPlayNext': autoPlayNext,
        'hardwareAcceleration': hardwareAcceleration,
        'subtitleEnabled': subtitleEnabled,
        'subtitleSize': subtitleSize.name,
        'subtitleDelaySec': subtitleDelaySec,
        'subtitleBackgroundOpacity': subtitleBackgroundOpacity,
        'subtitleColorHex': subtitleColorHex,
        'eqEnabled': eqEnabled,
        'eqPresetId': eqPresetId,
        'eqBands': eqBands,
        'volumeNormalization': volumeNormalization,
        'scanFolders': scanFolders,
        'showHiddenFiles': showHiddenFiles,
        'autoScanOnStart': autoScanOnStart,
        'touchGesturesEnabled': touchGesturesEnabled,
        'doubleTapSkipSec': doubleTapSkipSec,
        'mouseWheelVolumeStep': mouseWheelVolumeStep,
        'compactListRows': compactListRows,
        'showThumbnailsInList': showThumbnailsInList,
        'storagePermissionState': storagePermissionState.name,
        'mediaNotificationsEnabled': mediaNotificationsEnabled,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final bandsRaw = (json['eqBands'] as List<dynamic>?)
            ?.map((e) => (e as num).toDouble())
            .toList() ??
        const [0.0, 0.0, 0.0, 0.0, 0.0];
    final safeBands = bandsRaw.length == 5
        ? bandsRaw
        : const [0.0, 0.0, 0.0, 0.0, 0.0];

    return AppSettings(
      defaultSpeed: (json['defaultSpeed'] as num?)?.toDouble() ?? 1.0,
      autoResume: json['autoResume'] as bool? ?? true,
      skipSeconds: (json['skipSeconds'] as num?)?.toInt() ?? 10,
      autoPlayNext: json['autoPlayNext'] as bool? ?? true,
      hardwareAcceleration: json['hardwareAcceleration'] as bool? ?? true,
      subtitleEnabled: json['subtitleEnabled'] as bool? ?? true,
      subtitleSize: SubtitleSize.values.firstWhere(
        (v) => v.name == json['subtitleSize'],
        orElse: () => SubtitleSize.medium,
      ),
      subtitleDelaySec: (json['subtitleDelaySec'] as num?)?.toDouble() ?? 0.0,
      subtitleBackgroundOpacity:
          (json['subtitleBackgroundOpacity'] as num?)?.toDouble() ?? 0.72,
      subtitleColorHex: json['subtitleColorHex'] as String? ?? '#E2E2E3',
      eqEnabled: json['eqEnabled'] as bool? ?? false,
      eqPresetId: json['eqPresetId'] as String? ?? 'flat',
      eqBands: safeBands,
      volumeNormalization: json['volumeNormalization'] as bool? ?? false,
      scanFolders: ((json['scanFolders'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      showHiddenFiles: json['showHiddenFiles'] as bool? ?? false,
      autoScanOnStart: json['autoScanOnStart'] as bool? ?? true,
      touchGesturesEnabled: json['touchGesturesEnabled'] as bool? ?? true,
      doubleTapSkipSec: (json['doubleTapSkipSec'] as num?)?.toInt() ?? 10,
      mouseWheelVolumeStep: (json['mouseWheelVolumeStep'] as num?)?.toInt() ?? 5,
      compactListRows: json['compactListRows'] as bool? ?? false,
      showThumbnailsInList: json['showThumbnailsInList'] as bool? ?? true,
      storagePermissionState: PermissionStateValue.values.firstWhere(
        (v) => v.name == json['storagePermissionState'],
        orElse: () => PermissionStateValue.prompt,
      ),
      mediaNotificationsEnabled: json['mediaNotificationsEnabled'] as bool? ?? true,
    );
  }
}

class SavedStream {
  const SavedStream({
    required this.id,
    required this.title,
    required this.url,
    required this.category,
    required this.isLive,
    required this.addedAt,
    this.lastPlayedAt,
  });

  final String id;
  final String title;
  final String url;
  final StreamCategory category;
  final bool isLive;
  final int addedAt;
  final int? lastPlayedAt;

  SavedStream copyWith({
    String? title,
    StreamCategory? category,
    bool? isLive,
    int? lastPlayedAt,
  }) =>
      SavedStream(
        id: id,
        title: title ?? this.title,
        url: url,
        category: category ?? this.category,
        isLive: isLive ?? this.isLive,
        addedAt: addedAt,
        lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'category': category.name,
        'isLive': isLive,
        'addedAt': addedAt,
        if (lastPlayedAt != null) 'lastPlayedAt': lastPlayedAt,
      };

  factory SavedStream.fromJson(Map<String, dynamic> json) => SavedStream(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'Stream',
        url: json['url'] as String? ?? '',
        category: StreamCategory.values.firstWhere(
          (v) => v.name == json['category'],
          orElse: () => StreamCategory.live,
        ),
        isLive: json['isLive'] as bool? ?? false,
        addedAt: (json['addedAt'] as num?)?.toInt() ?? 0,
        lastPlayedAt: (json['lastPlayedAt'] as num?)?.toInt(),
      );
}

class DownloadJob {
  const DownloadJob({
    required this.id,
    required this.url,
    required this.fileName,
    required this.title,
    required this.status,
    required this.saveMode,
    required this.progress,
    required this.receivedBytes,
    required this.totalBytes,
    required this.speedBps,
    required this.startedAt,
    this.completedAt,
    this.mediaId,
    this.savedPath,
    this.error,
    this.mimeType,
  });

  final String id;
  final String url;
  final String fileName;
  final String title;
  final DownloadStatus status;
  final DownloadSaveMode saveMode;
  final int progress; // 0..100
  final int receivedBytes;
  final int totalBytes;
  final double speedBps;
  final int startedAt;
  final int? completedAt;
  final String? mediaId;
  final String? savedPath;
  final String? error;
  final String? mimeType;

  DownloadJob copyWith({
    DownloadStatus? status,
    int? progress,
    int? receivedBytes,
    int? totalBytes,
    double? speedBps,
    int? completedAt,
    String? mediaId,
    String? savedPath,
    String? error,
    String? mimeType,
    bool clearError = false,
  }) =>
      DownloadJob(
        id: id,
        url: url,
        fileName: fileName,
        title: title,
        status: status ?? this.status,
        saveMode: saveMode,
        progress: progress ?? this.progress,
        receivedBytes: receivedBytes ?? this.receivedBytes,
        totalBytes: totalBytes ?? this.totalBytes,
        speedBps: speedBps ?? this.speedBps,
        startedAt: startedAt,
        completedAt: completedAt ?? this.completedAt,
        mediaId: mediaId ?? this.mediaId,
        savedPath: savedPath ?? this.savedPath,
        error: clearError ? null : (error ?? this.error),
        mimeType: mimeType ?? this.mimeType,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'fileName': fileName,
        'title': title,
        'status': status.name,
        'saveMode': saveMode.name,
        'progress': progress,
        'receivedBytes': receivedBytes,
        'totalBytes': totalBytes,
        'speedBps': speedBps,
        'startedAt': startedAt,
        if (completedAt != null) 'completedAt': completedAt,
        if (mediaId != null) 'mediaId': mediaId,
        if (savedPath != null) 'savedPath': savedPath,
        if (error != null) 'error': error,
        if (mimeType != null) 'mimeType': mimeType,
      };

  factory DownloadJob.fromJson(Map<String, dynamic> json) => DownloadJob(
        id: json['id'] as String? ?? '',
        url: json['url'] as String? ?? '',
        fileName: json['fileName'] as String? ?? 'media.mp4',
        title: json['title'] as String? ?? 'Download',
        status: DownloadStatus.values.firstWhere(
          (v) => v.name == json['status'],
          orElse: () => DownloadStatus.failed,
        ),
        saveMode: DownloadSaveMode.values.firstWhere(
          (v) => v.name == json['saveMode'],
          orElse: () => DownloadSaveMode.both,
        ),
        progress: (json['progress'] as num?)?.toInt() ?? 0,
        receivedBytes: (json['receivedBytes'] as num?)?.toInt() ?? 0,
        totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
        speedBps: (json['speedBps'] as num?)?.toDouble() ?? 0,
        startedAt: (json['startedAt'] as num?)?.toInt() ?? 0,
        completedAt: (json['completedAt'] as num?)?.toInt(),
        mediaId: json['mediaId'] as String?,
        savedPath: json['savedPath'] as String?,
        error: json['error'] as String?,
        mimeType: json['mimeType'] as String?,
      );
}
