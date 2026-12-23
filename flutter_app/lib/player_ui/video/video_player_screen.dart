import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/components/artwork_frame.dart';
import '../../core/components/state_views.dart';
import '../../core/theme/kinetik_theme.dart';
import '../../core/types/media.dart' as km;
import '../../core/utils/format.dart';
import '../../services/audio_engine.dart';
import '../../services/subtitle_parser.dart';
import 'controls/controls.dart';

enum _VideoPanel { playlist, subtitles, sleep }

class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({
    super.key,
    required this.item,
    required this.queue,
    required this.initialPosition,
    required this.settings,
    required this.onUpdatePosition,
    required this.onSelectMedia,
    required this.onAddExternalSubtitle,
    required this.onUpdateSettings,
    required this.onClose,
    required this.onNotify,
  });

  final km.MediaItem item;
  final List<km.MediaItem> queue;
  final double initialPosition;
  final km.AppSettings settings;
  final void Function(String mediaId, double position, double duration)
      onUpdatePosition;
  final ValueChanged<km.MediaItem> onSelectMedia;
  final void Function(String mediaId, km.SubtitleTrack track)
      onAddExternalSubtitle;
  final ValueChanged<km.AppSettings> onUpdateSettings;
  final VoidCallback onClose;
  final ValueChanged<String> onNotify;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with SingleTickerProviderStateMixin {
  late final Player _player;
  late final VideoController _videoController;
  final FocusNode _focusNode = FocusNode();
  final List<StreamSubscription<dynamic>> _subs = [];

  double _currentTime = 0;
  double _duration = 0;
  bool _isPlaying = true;
  double _volume = 0.8;
  bool _muted = false;
  double _brightness = 1.0;
  late double _speed;
  km.LoopMode _loopMode = km.LoopMode.off;
  bool _shuffle = false;
  km.AspectRatioMode _aspectMode = km.AspectRatioMode.fit;
  String? _activeSubId;
  String? _activeEmbeddedSubId;
  String? _activeEmbeddedAudioId;
  List<SubtitleTrack> _embeddedSubs = const [];
  List<AudioTrack> _embeddedAudios = const [];
  late double _subDelay;

  bool _controlsVisible = true;
  bool _locked = false;
  bool _isFullscreen = false;
  bool _rotated = false;
  _VideoPanel? _activePanel;
  int? _sleepRemainingSec;
  String? _mediaError;

  String? _hudLabel;
  String? _hudValue;
  bool _volumeHudVisible = false;
  bool _brightnessHudVisible = false;
  double? _dragSeekTarget;
  int _dragSeekDelta = 0;

  // Colorless monochrome VLC-style double-tap wave state
  late final AnimationController _waveCtrl;
  String? _waveSide; // 'left' | 'right'

  Timer? _hideTimer;
  Timer? _volTimer;
  Timer? _briTimer;
  Timer? _hudTimer;
  Timer? _sleepTimer;
  Timer? _persistTimer;

  DateTime? _lastTapTime;
  String? _lastTapZone;

  Offset? _dragStartPos;
  String? _dragZone; // 'brightness' | 'volume' | 'seek'
  String? _lockedAxis; // 'horizontal' | 'vertical'
  double _dragStartTime = 0;
  double _dragStartBrightness = 1.0;
  double _dragStartVolume = 0.8;
  bool _didDrag = false;
  bool _didInitialSeek = false;

  @override
  void initState() {
    super.initState();
    _speed = widget.settings.defaultSpeed;
    _subDelay = widget.settings.subtitleDelaySec;
    _duration = widget.item.duration;
    _currentTime = widget.initialPosition;
    _activeSubId =
        widget.settings.subtitleEnabled && widget.item.subtitles.isNotEmpty
            ? widget.item.subtitles.first.id
            : null;

    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _waveSide = null);
        }
      });

    _player = Player(
      configuration: const PlayerConfiguration(
        bufferSize: 32 * 1024 * 1024,
      ),
    );
    _videoController = VideoController(_player);

    _bindPlayerStreams();
    unawaited(_openMedia(widget.item, widget.initialPosition));
    unawaited(_applyHwAccel());
    unawaited(WakelockPlus.enable());

    _persistTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_duration > 0) {
        widget.onUpdatePosition(widget.item.id, _currentTime, _duration);
      }
    });

    _resetAutoHide();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant VideoPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _didInitialSeek = false;
      setState(() {
        _currentTime = widget.initialPosition;
        _duration = widget.item.duration;
        _mediaError = null;
        _activeSubId =
            widget.settings.subtitleEnabled && widget.item.subtitles.isNotEmpty
                ? widget.item.subtitles.first.id
                : null;
      });
      unawaited(_openMedia(widget.item, widget.initialPosition));
    }
    if (oldWidget.settings.eqEnabled != widget.settings.eqEnabled ||
        oldWidget.settings.eqBands != widget.settings.eqBands ||
        oldWidget.settings.volumeNormalization !=
            widget.settings.volumeNormalization) {
      unawaited(_applyAudioFilters());
    }
  }

  @override
  void dispose() {
    if (_duration > 0) {
      widget.onUpdatePosition(widget.item.id, _currentTime, _duration);
    }
    _hideTimer?.cancel();
    _volTimer?.cancel();
    _briTimer?.cancel();
    _hudTimer?.cancel();
    _sleepTimer?.cancel();
    _persistTimer?.cancel();
    _waveCtrl.dispose();
    _focusNode.dispose();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_restoreSystemState());
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _restoreSystemState() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        await ScreenBrightness.instance.resetApplicationScreenBrightness();
      } catch (_) {}
      try {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } catch (_) {}
    } else if (_isFullscreen && Platform.isWindows) {
      try {
        await windowManager.setFullScreen(false);
      } catch (_) {}
    }
  }

  Future<void> _applyHwAccel() async {
    try {
      final native = _player.platform;
      if (native is NativePlayer) {
        await native.setProperty(
          'hwdec',
          widget.settings.hardwareAcceleration ? 'auto-safe' : 'no',
        );
      }
    } catch (_) {}
  }

  Future<void> _applyAudioFilters() async {
    await KinetikAudioEngine.instance.setVolume(_player, _volume, _muted);
    await KinetikAudioEngine.instance.setEq(
      _player,
      enabled: widget.settings.eqEnabled,
      bands: widget.settings.eqBands,
      volumeNormalization: widget.settings.volumeNormalization,
    );
  }

  void _bindPlayerStreams() {
    _subs.add(_player.stream.playing.listen((playing) {
      if (!mounted) return;
      setState(() => _isPlaying = playing);
      _resetAutoHide();
    }));
    _subs.add(_player.stream.position.listen((pos) {
      if (!mounted) return;
      setState(() => _currentTime = pos.inMilliseconds / 1000.0);
    }));
    _subs.add(_player.stream.duration.listen((dur) {
      if (!mounted) return;
      final secs = dur.inMilliseconds / 1000.0;
      if (secs > 0) {
        setState(() => _duration = secs);
        if (!_didInitialSeek &&
            widget.initialPosition > 1 &&
            widget.initialPosition < secs - 2) {
          _didInitialSeek = true;
          unawaited(
            _player.seek(Duration(milliseconds: (widget.initialPosition * 1000).round())),
          );
        }
      }
    }));
    _subs.add(_player.stream.tracks.listen((tracks) {
      if (!mounted) return;
      setState(() {
        _embeddedSubs = tracks.subtitle
            .where((t) => t.id != 'auto' && t.id != 'no')
            .toList();
        _embeddedAudios = tracks.audio
            .where((t) => t.id != 'auto' && t.id != 'no')
            .toList();
      });
    }));
    _subs.add(_player.stream.track.listen((track) {
      if (!mounted) return;
      setState(() {
        _activeEmbeddedSubId = track.subtitle.id == 'no' ? null : track.subtitle.id;
        _activeEmbeddedAudioId = track.audio.id;
      });
    }));
    _subs.add(_player.stream.completed.listen((done) {
      if (!mounted || !done) return;
      if (_loopMode == km.LoopMode.one) {
        unawaited(_seekTo(0));
        unawaited(_player.play());
      } else {
        _handleNext();
      }
    }));
    _subs.add(_player.stream.error.listen((err) {
      if (!mounted || err.trim().isEmpty) return;
      setState(() => _mediaError = err);
    }));
  }

  Future<void> _openMedia(km.MediaItem item, double startPos) async {
    try {
      await _player.open(Media(item.path), play: true);
      await _player.setRate(_speed);
      await _applyAudioFilters();
      if (startPos > 1) {
        _didInitialSeek = false;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _mediaError = 'Could not open this media file: $e');
      }
    }
  }

  Future<void> _seekTo(double seconds) async {
    final safeMax = _duration > 0 ? _duration : seconds;
    final target = clampDouble(seconds, 0, safeMax);
    setState(() => _currentTime = target);
    await _player.seek(Duration(milliseconds: (target * 1000).round()));
  }

  void _skipBy(int delta) {
    final target = clampDouble(
      _currentTime + delta,
      0,
      _duration > 0 ? _duration : _currentTime + delta.abs(),
    );
    unawaited(_seekTo(target));
    _showHud(delta > 0 ? '+${delta}s' : '${delta}s', formatTime(target));
  }

  void _showHud(String label, [String? value]) {
    _hudTimer?.cancel();
    setState(() {
      _hudLabel = label;
      _hudValue = value;
    });
    _hudTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _hudLabel = null;
        _hudValue = null;
      });
    });
  }

  void _revealVolumeHud() {
    _volTimer?.cancel();
    setState(() => _volumeHudVisible = true);
    _volTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _volumeHudVisible = false);
    });
  }

  void _revealBrightnessHud() {
    _briTimer?.cancel();
    setState(() => _brightnessHudVisible = true);
    _briTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _brightnessHudVisible = false);
    });
  }

  void _resetAutoHide() {
    _hideTimer?.cancel();
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    if (_isPlaying && _activePanel == null) {
      _hideTimer = Timer(const Duration(milliseconds: 3200), () {
        if (mounted && _isPlaying && _activePanel == null) {
          setState(() => _controlsVisible = false);
        }
      });
    }
  }

  Future<void> _setVolume(double next) async {
    final clamped = clampDouble(next, 0.0, 2.0);
    setState(() {
      _volume = clamped;
      _muted = false;
    });
    await KinetikAudioEngine.instance.setVolume(_player, clamped, false);
    _revealVolumeHud();
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    setState(() => _muted = next);
    await KinetikAudioEngine.instance.setVolume(_player, _volume, next);
    _revealVolumeHud();
  }

  Future<void> _setBrightness(double next) async {
    final clamped = clampDouble(next, 0.35, 1.35);
    setState(() => _brightness = clamped);
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        await ScreenBrightness.instance
            .setApplicationScreenBrightness(clamped.clamp(0.1, 1.0));
      } catch (_) {}
    }
    _revealBrightnessHud();
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  void _handleNext() {
    if (widget.queue.isEmpty) return;
    if (_shuffle && widget.queue.length > 1) {
      final others =
          widget.queue.where((e) => e.id != widget.item.id).toList();
      final pick = others[math.Random().nextInt(others.length)];
      widget.onSelectMedia(pick);
      return;
    }
    final idx = widget.queue.indexWhere((e) => e.id == widget.item.id);
    if (idx >= 0 && idx + 1 < widget.queue.length) {
      widget.onSelectMedia(widget.queue[idx + 1]);
    } else if (_loopMode == km.LoopMode.all) {
      widget.onSelectMedia(widget.queue.first);
    } else {
      unawaited(_player.pause());
    }
  }

  void _handlePrev() {
    if (_currentTime > 4) {
      unawaited(_seekTo(0));
      return;
    }
    final idx = widget.queue.indexWhere((e) => e.id == widget.item.id);
    if (idx > 0) {
      widget.onSelectMedia(widget.queue[idx - 1]);
    } else if (widget.queue.isNotEmpty) {
      widget.onSelectMedia(widget.queue.last);
    }
  }

  void _cycleAspect() {
    const order = km.AspectRatioMode.values;
    final next = order[(order.indexOf(_aspectMode) + 1) % order.length];
    setState(() => _aspectMode = next);
    _showHud('Aspect ratio', next.label);
  }

  void _cycleLoop() {
    const order = km.LoopMode.values;
    final next = order[(order.indexOf(_loopMode) + 1) % order.length];
    setState(() => _loopMode = next);
    _showHud(
      'Loop',
      next == km.LoopMode.off
          ? 'Off'
          : next == km.LoopMode.one
              ? 'Single'
              : 'All',
    );
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    try {
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        await windowManager.setFullScreen(next);
      } else {
        await SystemChrome.setEnabledSystemUIMode(
          next ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
        );
      }
    } catch (_) {
      widget.onNotify('Fullscreen toggle unavailable on this device');
    }
  }

  void _notifyPip() {
    widget.onNotify(
      Platform.isAndroid
          ? 'Android Picture-in-Picture activates automatically when leaving the app during playback'
          : 'Picture-in-Picture is supported on Android devices',
    );
  }

  Future<void> _captureScreenshot() async {
    try {
      final bytes = await _player.screenshot();
      if (bytes == null || bytes.isEmpty) {
        widget.onNotify('Unable to capture frame right now');
        return;
      }
      final dir = await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
      final safeName = widget.item.title.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
      final stamp = formatTime(_currentTime).replaceAll(':', '-');
      final outPath = p.join(dir.path, 'kinetik_${safeName}_$stamp.png');
      await File(outPath).writeAsBytes(bytes);
      widget.onNotify('Screenshot saved to $outPath');
    } catch (_) {
      widget.onNotify('Unable to capture frame from this stream');
    }
  }

  Future<void> _pickExternalSubtitle() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['srt', 'vtt'],
    );
    final filePath = res?.files.single.path;
    if (filePath == null) return;
    try {
      final content = await File(filePath).readAsString();
      final cues = parseSubtitleFile(content);
      if (cues.isEmpty) {
        widget.onNotify('No valid subtitle cues found in file');
        return;
      }
      final track = km.SubtitleTrack(
        id: 'ext-${DateTime.now().millisecondsSinceEpoch}',
        label: p.basename(filePath),
        language: 'ext',
        cues: cues,
        external: true,
        filePath: filePath,
      );
      widget.onAddExternalSubtitle(widget.item.id, track);
      await _player.setSubtitleTrack(SubtitleTrack.no());
      setState(() {
        _activeSubId = track.id;
        _activeEmbeddedSubId = null;
      });
      widget.onNotify('Loaded ${cues.length} subtitle cues');
    } catch (_) {
      widget.onNotify('Could not read subtitle file');
    }
  }

  void _setSleepMinutes(int minutes) {
    _sleepTimer?.cancel();
    if (minutes <= 0) {
      setState(() {
        _sleepRemainingSec = null;
        _activePanel = null;
      });
      widget.onNotify('Sleep timer turned off');
      return;
    }
    setState(() {
      _sleepRemainingSec = minutes * 60;
      _activePanel = null;
    });
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final rem = (_sleepRemainingSec ?? 1) - 1;
      if (rem <= 0) {
        t.cancel();
        setState(() => _sleepRemainingSec = null);
        unawaited(_player.pause());
        widget.onNotify('Sleep timer paused playback');
      } else {
        setState(() => _sleepRemainingSec = rem);
      }
    });
    widget.onNotify('Sleep timer set for $minutes min');
  }

  void _triggerDoubleTapWave(String side) {
    final step = widget.settings.doubleTapSkipSec;
    unawaited(_seekTo(_currentTime + (side == 'right' ? step : -step)));
    setState(() => _waveSide = side);
    _waveCtrl.forward(from: 0);
  }

  void _handleTapUp(TapUpDetails details, double width) {
    if (_didDrag) {
      _didDrag = false;
      return;
    }
    if (_activePanel != null) {
      setState(() => _activePanel = null);
      return;
    }
    final relX = width > 0 ? details.localPosition.dx / width : 0.5;
    final zone = relX < 0.3
        ? 'left'
        : relX > 0.7
            ? 'right'
            : 'center';

    final now = DateTime.now();
    if (!_locked &&
        _lastTapZone == zone &&
        _lastTapTime != null &&
        now.difference(_lastTapTime!).inMilliseconds < 320) {
      _lastTapTime = null;
      _lastTapZone = null;
      if (zone == 'center') {
        unawaited(_togglePlay());
        _showHud(_isPlaying ? 'Paused' : 'Playing');
      } else {
        _triggerDoubleTapWave(zone);
      }
      return;
    }
    _lastTapTime = now;
    _lastTapZone = zone;
    if (_controlsVisible) {
      setState(() => _controlsVisible = false);
    } else {
      _resetAutoHide();
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent || _locked) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyK) {
      unawaited(_togglePlay());
      _showHud(_isPlaying ? 'Paused' : 'Playing');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _skipBy(-widget.settings.skipSeconds);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _skipBy(widget.settings.skipSeconds);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      unawaited(_setVolume(_volume + 0.05));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      unawaited(_setVolume(_volume - 0.05));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyM) {
      unawaited(_toggleMute());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF) {
      unawaited(_toggleFullscreen());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyP) {
      _notifyPip();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS) {
      unawaited(_captureScreenshot());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyC) {
      if (_activeSubId != null || _activeEmbeddedSubId != null) {
        setState(() {
          _activeSubId = null;
          _activeEmbeddedSubId = null;
        });
        unawaited(_player.setSubtitleTrack(SubtitleTrack.no()));
        _showHud('Subtitles', 'Off');
      } else if (widget.item.subtitles.isNotEmpty) {
        setState(() => _activeSubId = widget.item.subtitles.first.id);
        _showHud('Subtitles', 'On');
      } else if (_embeddedSubs.isNotEmpty) {
        final first = _embeddedSubs.first;
        unawaited(_player.setSubtitleTrack(first));
        setState(() => _activeEmbeddedSubId = first.id);
        _showHud('Subtitles', first.title ?? first.language ?? 'On');
      } else {
        _showHud('Subtitles', 'None available');
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.bracketLeft) {
      final next = clampDouble(_speed - 0.25, 0.5, 2.0);
      setState(() => _speed = next);
      unawaited(_player.setRate(next));
      _showHud('Speed', '${next}x');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.bracketRight) {
      final next = clampDouble(_speed + 0.25, 0.5, 2.0);
      setState(() => _speed = next);
      unawaited(_player.setRate(next));
      _showHud('Speed', '${next}x');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (_activePanel != null) {
        setState(() => _activePanel = null);
      } else {
        widget.onClose();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildVideoSurface() {
    BoxFit fit = BoxFit.contain;
    double? forcedRatio;
    switch (_aspectMode) {
      case km.AspectRatioMode.fit:
        fit = BoxFit.contain;
        break;
      case km.AspectRatioMode.fill:
        fit = BoxFit.cover;
        break;
      case km.AspectRatioMode.ratio16x9:
        fit = BoxFit.cover;
        forcedRatio = 16 / 9;
        break;
      case km.AspectRatioMode.ratio4x3:
        fit = BoxFit.cover;
        forcedRatio = 4 / 3;
        break;
      case km.AspectRatioMode.ratio21x9:
        fit = BoxFit.cover;
        forcedRatio = 21 / 9;
        break;
    }

    final video = Video(
      controller: _videoController,
      fit: fit,
      controls: NoVideoControls,
    );

    final framed = forcedRatio != null
        ? Center(child: AspectRatio(aspectRatio: forcedRatio, child: video))
        : video;

    final transformed = _rotated
        ? Transform.rotate(
            angle: math.pi / 2,
            child: Transform.scale(scale: 1.25, child: framed),
          )
        : framed;

    // Software brightness veil fallback (especially on Windows where
    // ScreenBrightness does not dim an embedded video window).
    final overlayOpacity = _brightness < 1.0
        ? clampDouble((1.0 - _brightness) * 0.72, 0, 0.58)
        : 0.0;
    final liftOpacity = _brightness > 1.0
        ? clampDouble((_brightness - 1.0) * 0.25, 0, 0.14)
        : 0.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        transformed,
        if (overlayOpacity > 0)
          IgnorePointer(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: overlayOpacity),
            ),
          ),
        if (liftOpacity > 0)
          IgnorePointer(
            child: ColoredBox(
              color: Colors.white.withValues(alpha: liftOpacity),
            ),
          ),
      ],
    );
  }

  Widget _buildDoubleTapWave() {
    if (_waveSide == null) return const SizedBox.shrink();
    final isRight = _waveSide == 'right';
    return Positioned(
      top: 0,
      bottom: 0,
      left: isRight ? null : 0,
      right: isRight ? 0 : null,
      width: (MediaQuery.sizeOf(context).width * 0.34).clamp(120.0, 300.0),
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _waveCtrl,
          builder: (context, _) {
            final t = _waveCtrl.value;
            // Quick flash in, soft fade out — colorless monochrome VLC wave
            final veilAlpha =
                t < 0.22 ? (t / 0.22) : (1.0 - (t - 0.22) / 0.78);
            final rippleScale = 0.55 + t * 0.85;
            final rippleAlpha = (1.0 - t) * 0.12;
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  top: -40,
                  bottom: -40,
                  left: isRight ? null : 0,
                  right: isRight ? 0 : null,
                  width: 300,
                  child: Opacity(
                    opacity: veilAlpha.clamp(0.0, 1.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.horizontal(
                          right: isRight
                              ? Radius.zero
                              : const Radius.elliptical(220, 420),
                          left: isRight
                              ? const Radius.elliptical(220, 420)
                              : Radius.zero,
                        ),
                        gradient: LinearGradient(
                          begin: isRight
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          end: isRight
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          colors: [
                            Colors.white.withValues(alpha: 0.11),
                            Colors.white.withValues(alpha: 0.05),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Transform.scale(
                  scale: rippleScale,
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: rippleAlpha),
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (idx) {
                    final order = isRight ? idx : 2 - idx;
                    final delay = order * 0.14;
                    final localT =
                        ((t - delay) / (1.0 - delay)).clamp(0.0, 1.0);
                    final cAlpha = localT < 0.35
                        ? localT / 0.35
                        : (1.0 - localT) / 0.65;
                    return Opacity(
                      opacity: (cAlpha * 0.92).clamp(0.0, 1.0),
                      child: Icon(
                        isRight
                            ? LucideIcons.chevronRight
                            : LucideIcons.chevronLeft,
                        size: 22,
                        color: Colors.white,
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildActiveSubtitle() {
    if (_activeSubId == null || _mediaError != null) {
      return const SizedBox.shrink();
    }
    km.SubtitleTrack? track;
    for (final s in widget.item.subtitles) {
      if (s.id == _activeSubId) {
        track = s;
        break;
      }
    }
    final cue = findActiveCue(track?.cues, _currentTime, _subDelay);
    if (cue == null) return const SizedBox.shrink();

    final fontSize = switch (widget.settings.subtitleSize) {
      km.SubtitleSize.small => 14.5,
      km.SubtitleSize.large => 21.0,
      km.SubtitleSize.medium => 17.5,
    };

    return Positioned(
      left: 16,
      right: 16,
      bottom: _controlsVisible ? 104 : 32,
      child: IgnorePointer(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 760),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceLowest.withValues(
                alpha: widget.settings.subtitleBackgroundOpacity,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              cue.text,
              textAlign: TextAlign.center,
              style: KinetikTheme.bodyStyle(
                size: fontSize,
                weight: FontWeight.w500,
                color: parseHexColor(widget.settings.subtitleColorHex),
                height: 1.35,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSidePanel() {
    if (_activePanel == null) return const SizedBox.shrink();
    final title = switch (_activePanel!) {
      _VideoPanel.playlist => 'Playlist',
      _VideoPanel.subtitles => 'Subtitles & audio',
      _VideoPanel.sleep => 'Sleep timer',
    };

    return Positioned(
      top: 0,
      right: 0,
      bottom: 0,
      width: math.min(320, MediaQuery.sizeOf(context).width),
      child: Container(
        decoration: BoxDecoration(
          color: KinetikColors.obsidian.withValues(alpha: 0.96),
          border: Border(
            left: BorderSide(
              color: KinetikColors.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
        ),
        child: SafeArea(
          left: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: KinetikTheme.displayStyle(
                          size: 16,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _activePanel = null),
                      icon: const Icon(LucideIcons.x, size: 16),
                      color: KinetikColors.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: switch (_activePanel!) {
                    _VideoPanel.playlist => _buildPlaylistPanel(),
                    _VideoPanel.subtitles => _buildSubtitlesPanel(),
                    _VideoPanel.sleep => _buildSleepPanel(),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaylistPanel() {
    return ListView.builder(
      itemCount: widget.queue.length,
      itemBuilder: (context, idx) {
        final qItem = widget.queue[idx];
        final active = qItem.id == widget.item.id;
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Material(
            color: active ? KinetikColors.surfaceHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () => widget.onSelectMedia(qItem),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: ArtworkFrame(
                        kind: qItem.kind,
                        thumbnailPath: qItem.thumbnailPath,
                        borderRadius: 8,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            qItem.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KinetikTheme.bodyStyle(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: active
                                  ? KinetikColors.accent
                                  : KinetikColors.onSurface,
                            ),
                          ),
                          Text(
                            formatTime(qItem.duration),
                            style: KinetikTheme.monoStyle(
                              size: 11,
                              color: KinetikColors.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSubtitlesPanel() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Subtitle track',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w600,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          _PanelOptionTile(
            label: 'Off',
            active: _activeSubId == null && _activeEmbeddedSubId == null,
            onTap: () {
              setState(() {
                _activeSubId = null;
                _activeEmbeddedSubId = null;
              });
              unawaited(_player.setSubtitleTrack(SubtitleTrack.no()));
            },
          ),
          for (final t in widget.item.subtitles)
            _PanelOptionTile(
              label: t.label,
              active: _activeSubId == t.id,
              onTap: () {
                setState(() {
                  _activeSubId = t.id;
                  _activeEmbeddedSubId = null;
                });
                unawaited(_player.setSubtitleTrack(SubtitleTrack.no()));
              },
            ),
          for (final et in _embeddedSubs)
            _PanelOptionTile(
              label: et.title ?? et.language ?? 'Track ${et.id}',
              active: _activeEmbeddedSubId == et.id,
              onTap: () {
                setState(() {
                  _activeSubId = null;
                  _activeEmbeddedSubId = et.id;
                });
                unawaited(_player.setSubtitleTrack(et));
              },
            ),
          const SizedBox(height: 10),
          Material(
            color: KinetikColors.surfaceHigh,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap: _pickExternalSubtitle,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(LucideIcons.upload, size: 14),
                    const SizedBox(width: 8),
                    Text(
                      'Load external (.srt / .vtt)',
                      style: KinetikTheme.bodyStyle(
                        size: 12,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Subtitle delay',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w600,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _MiniStepBtn(
                  label: '−',
                  onTap: () => setState(() => _subDelay -= 0.25),
                ),
                Text(
                  '${_subDelay > 0 ? '+' : ''}${_subDelay.toStringAsFixed(2)}s',
                  style: KinetikTheme.monoStyle(
                    size: 12,
                    color: KinetikColors.onSurface,
                  ),
                ),
                _MiniStepBtn(
                  label: '+',
                  onTap: () => setState(() => _subDelay += 0.25),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Subtitle size',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w600,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceLow,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: km.SubtitleSize.values.map((sz) {
                final active = widget.settings.subtitleSize == sz;
                return Expanded(
                  child: InkWell(
                    onTap: () => widget.onUpdateSettings(
                      widget.settings.copyWith(subtitleSize: sz),
                    ),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: active
                            ? KinetikColors.surfaceHighest
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        sz.name[0].toUpperCase() + sz.name.substring(1),
                        style: KinetikTheme.bodyStyle(
                          size: 12,
                          weight: FontWeight.w600,
                          color: active
                              ? KinetikColors.onSurface
                              : KinetikColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (_embeddedAudios.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'Audio track',
              style: KinetikTheme.bodyStyle(
                size: 12,
                weight: FontWeight.w600,
                color: KinetikColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            for (final at in _embeddedAudios)
              _PanelOptionTile(
                label: at.title ?? at.language ?? 'Audio ${at.id}',
                subtitle: [
                  if (at.codec != null) at.codec!,
                  if (at.channels != null) at.channels!,
                ].join(' · '),
                active: _activeEmbeddedAudioId == at.id,
                onTap: () {
                  unawaited(_player.setAudioTrack(at));
                  setState(() => _activeEmbeddedAudioId = at.id);
                  _showHud('Audio track', at.title ?? at.language ?? at.id);
                },
              ),
          ],
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.sun,
                    size: 14,
                    color: KinetikColors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Brightness',
                    style: KinetikTheme.bodyStyle(
                      size: 12,
                      color: KinetikColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Text(
                '${(_brightness * 100).round()}%',
                style: KinetikTheme.monoStyle(size: 12),
              ),
            ],
          ),
          Slider(
            value: _brightness.clamp(0.4, 1.3),
            min: 0.4,
            max: 1.3,
            onChanged: (v) => unawaited(_setBrightness(v)),
          ),
        ],
      ),
    );
  }

  Widget _buildSleepPanel() {
    const options = [0, 15, 30, 45, 60];
    return ListView(
      children: options.map((mins) {
        final active = mins == 0 && _sleepRemainingSec == null;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: active
                ? KinetikColors.surfaceHigh
                : KinetikColors.surfaceLow,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () => _setSleepMinutes(mins),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Text(
                  mins == 0 ? 'Off' : '$mins minutes',
                  style: KinetikTheme.bodyStyle(
                    size: 14,
                    weight: FontWeight.w600,
                    color: active
                        ? KinetikColors.accent
                        : KinetikColors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 640;
    final topSafe = MediaQuery.viewPaddingOf(context).top;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Material(
        color: KinetikColors.playerBlack,
        child: Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent && !_locked && _activePanel == null) {
              final step = widget.settings.mouseWheelVolumeStep / 100.0;
              final delta = event.scrollDelta.dy < 0 ? step : -step;
              unawaited(_setVolume(_volume + delta));
            }
          },
          child: MouseRegion(
            onHover: (_) {
              if (!_locked && _activePanel == null) _resetAutoHide();
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Gesture stage & video surface
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _handleTapUp(d, size.width),
                  onPanStart: (d) {
                    if (!widget.settings.touchGesturesEnabled ||
                        _locked ||
                        _activePanel != null) {
                      return;
                    }
                    _didDrag = false;
                    _dragStartPos = d.localPosition;
                    _lockedAxis = null;
                    _dragStartTime = _currentTime;
                    _dragStartBrightness = _brightness;
                    _dragStartVolume = _volume;
                    final relX = size.width > 0
                        ? d.localPosition.dx / size.width
                        : 0.5;
                    _dragZone = relX < 0.35
                        ? 'brightness'
                        : relX > 0.65
                            ? 'volume'
                            : 'seek';
                  },
                  onPanUpdate: (d) {
                    if (_dragStartPos == null ||
                        !widget.settings.touchGesturesEnabled ||
                        _locked) {
                      return;
                    }
                    final dx = d.localPosition.dx - _dragStartPos!.dx;
                    final dy = _dragStartPos!.dy - d.localPosition.dy;
                    if (_lockedAxis == null &&
                        (dx.abs() > 10 || dy.abs() > 10)) {
                      _lockedAxis =
                          dx.abs() >= dy.abs() ? 'horizontal' : 'vertical';
                    }
                    if (_lockedAxis == 'horizontal') {
                      _didDrag = true;
                      final span = math.max(
                        30.0,
                        math.min(_duration > 0 ? _duration : 120.0, 180.0),
                      );
                      final delta = (dx / math.max(1.0, size.width)) * span;
                      final target = _duration > 0
                          ? clampDouble(_dragStartTime + delta, 0, _duration)
                          : math.max(0.0, _dragStartTime + delta);
                      unawaited(_seekTo(target));
                      setState(() {
                        _dragSeekTarget = target;
                        _dragSeekDelta = (target - _dragStartTime).round();
                      });
                    } else if (_lockedAxis == 'vertical' &&
                        _dragZone == 'brightness') {
                      _didDrag = true;
                      unawaited(_setBrightness(_dragStartBrightness + dy / 240));
                    } else if (_lockedAxis == 'vertical' &&
                        _dragZone == 'volume') {
                      _didDrag = true;
                      unawaited(_setVolume(_dragStartVolume + dy / 160));
                    }
                  },
                  onPanEnd: (_) {
                    _dragStartPos = null;
                    _lockedAxis = null;
                    setState(() => _dragSeekTarget = null);
                  },
                  onPanCancel: () {
                    _dragStartPos = null;
                    _lockedAxis = null;
                    setState(() => _dragSeekTarget = null);
                  },
                  child: _mediaError != null
                      ? Center(
                          child: ErrorState(
                            title: 'Unplayable file',
                            description: _mediaError!,
                            actionLabel: 'Back to library',
                            onAction: widget.onClose,
                          ),
                        )
                      : _buildVideoSurface(),
                ),

                _buildActiveSubtitle(),
                _buildDoubleTapWave(),

                // Horizontal drag-to-seek preview pill
                if (_dragSeekTarget != null)
                  Center(
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: KinetikColors.obsidian.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  formatTime(_dragSeekTarget!),
                                  style: KinetikTheme.monoStyle(
                                    size: 16,
                                    weight: FontWeight.w700,
                                    color: KinetikColors.onSurface,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _dragSeekDelta >= 0
                                      ? '+${_dragSeekDelta}s'
                                      : '${_dragSeekDelta}s',
                                  style: KinetikTheme.monoStyle(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: KinetikColors.accent,
                                  ),
                                ),
                              ],
                            ),
                            if (_duration > 0) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                width: 128,
                                height: 4,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: ColoredBox(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: clampDouble(
                                        _dragSeekTarget! / _duration,
                                        0,
                                        1,
                                      ),
                                      child: const ColoredBox(
                                        color: KinetikColors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                // Transient HUD pill
                if (_hudLabel != null && _dragSeekTarget == null)
                  Positioned(
                    top: topSafe + 72,
                    left: 16,
                    right: 16,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color:
                                KinetikColors.obsidian.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _hudLabel!,
                                style: KinetikTheme.bodyStyle(
                                  size: 12,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              if (_hudValue != null) ...[
                                const SizedBox(width: 8),
                                Text(
                                  _hudValue!,
                                  style: KinetikTheme.monoStyle(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: KinetikColors.accent,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Lock overlay button
                if (_locked)
                  Positioned(
                    left: 20,
                    top: size.height / 2 - 24,
                    child: Material(
                      color: KinetikColors.obsidian.withValues(alpha: 0.9),
                      shape: const CircleBorder(),
                      elevation: 8,
                      child: InkWell(
                        onTap: () {
                          setState(() => _locked = false);
                          _resetAutoHide();
                        },
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            LucideIcons.unlock,
                            size: 20,
                            color: KinetikColors.accent,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Floating chrome when unlocked
                if (!_locked && _mediaError == null) ...[
                  // Top gradient bar
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      ignoring: !_controlsVisible,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _controlsVisible ? 1 : 0,
                        child: Container(
                          padding: EdgeInsets.fromLTRB(
                            12,
                            topSafe + 10,
                            12,
                            28,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.85),
                                Colors.black.withValues(alpha: 0.45),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: widget.onClose,
                                tooltip: 'Back to library',
                                icon: const Icon(LucideIcons.arrowLeft, size: 20),
                                color: KinetikColors.onSurface,
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: KinetikTheme.displayStyle(
                                        size: isWide ? 17 : 14.5,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${widget.item.folder}${_sleepRemainingSec != null ? ' · Sleep in ${formatTime(_sleepRemainingSec!.toDouble())}' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: KinetikTheme.bodyStyle(
                                        size: 11.5,
                                        color: KinetikColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isWide)
                                _TopIconBtn(
                                  icon: LucideIcons.shuffle,
                                  tooltip: 'Toggle shuffle',
                                  active: _shuffle,
                                  onPressed: () =>
                                      setState(() => _shuffle = !_shuffle),
                                ),
                              if (size.width >= 768)
                                _TopIconBtn(
                                  icon: LucideIcons.pictureInPicture2,
                                  tooltip: 'Picture in picture',
                                  onPressed: _notifyPip,
                                ),
                              if (isWide)
                                _TopIconBtn(
                                  icon: LucideIcons.camera,
                                  tooltip: 'Capture screenshot',
                                  onPressed: () =>
                                      unawaited(_captureScreenshot()),
                                ),
                              _TopIconBtn(
                                icon: LucideIcons.lock,
                                tooltip: 'Lock controls',
                                onPressed: () => setState(() => _locked = true),
                              ),
                              if (!isWide)
                                _TopIconBtn(
                                  icon: LucideIcons.smartphone,
                                  tooltip: 'Rotate viewport',
                                  active: _rotated,
                                  onPressed: () =>
                                      setState(() => _rotated = !_rotated),
                                ),
                              _TopIconBtn(
                                icon: LucideIcons.moon,
                                tooltip: 'Sleep timer',
                                active: _sleepRemainingSec != null,
                                onPressed: () => setState(
                                  () => _activePanel =
                                      _activePanel == _VideoPanel.sleep
                                          ? null
                                          : _VideoPanel.sleep,
                                ),
                              ),
                              _TopIconBtn(
                                icon: LucideIcons.listVideo,
                                tooltip: 'Playlist queue',
                                active: _activePanel == _VideoPanel.playlist,
                                onPressed: () => setState(
                                  () => _activePanel =
                                      _activePanel == _VideoPanel.playlist
                                          ? null
                                          : _VideoPanel.playlist,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Side HUD capsules (opposite sides matching TS player)
                  Positioned(
                    left: isWide ? 16 : 12,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: SideHudCapsule(
                        kind: SideHudKind.volume,
                        value: _volume,
                        min: 0,
                        max: 2,
                        muted: _muted,
                        visible: _volumeHudVisible,
                        onInteractStart: _revealVolumeHud,
                        onChange: (next) => unawaited(_setVolume(next)),
                      ),
                    ),
                  ),
                  Positioned(
                    right: isWide ? 16 : 12,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: SideHudCapsule(
                        kind: SideHudKind.brightness,
                        value: _brightness,
                        min: 0.35,
                        max: 1.35,
                        visible: _brightnessHudVisible,
                        onInteractStart: _revealBrightnessHud,
                        onChange: (next) => unawaited(_setBrightness(next)),
                      ),
                    ),
                  ),

                  // Bottom control bar
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: VideoControlBar(
                      currentTime: _currentTime,
                      duration: _duration,
                      speed: _speed,
                      aspectMode: _aspectMode,
                      isPlaying: _isPlaying,
                      loopMode: _loopMode,
                      subtitlesActive: _activeSubId != null ||
                          _activeEmbeddedSubId != null,
                      isFullscreen: _isFullscreen,
                      visible: _controlsVisible,
                      onSeek: (t) => unawaited(_seekTo(t)),
                      onSpeedChange: (rate) {
                        setState(() => _speed = rate);
                        unawaited(_player.setRate(rate));
                        _showHud('Speed', '${rate}x');
                      },
                      onCycleAspect: _cycleAspect,
                      onPrev: _handlePrev,
                      onTogglePlay: () => unawaited(_togglePlay()),
                      onNext: _handleNext,
                      onCycleLoop: _cycleLoop,
                      onToggleSubtitles: () => setState(
                        () => _activePanel =
                            _activePanel == _VideoPanel.subtitles
                                ? null
                                : _VideoPanel.subtitles,
                      ),
                      onToggleFullscreen: () => unawaited(_toggleFullscreen()),
                    ),
                  ),

                  _buildSidePanel(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopIconBtn extends StatelessWidget {
  const _TopIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 18),
      color: active ? KinetikColors.accent : KinetikColors.onSurfaceVariant,
      style: active
          ? IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.14),
            )
          : null,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _PanelOptionTile extends StatelessWidget {
  const _PanelOptionTile({
    required this.label,
    required this.active,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? KinetikColors.surfaceHigh : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          hoverColor: KinetikColors.surfaceLow,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KinetikTheme.bodyStyle(
                    size: 13,
                    weight: active ? FontWeight.w600 : FontWeight.w400,
                    color: active
                        ? KinetikColors.accent
                        : KinetikColors.onSurfaceVariant,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    style: KinetikTheme.bodyStyle(
                      size: 11,
                      color: KinetikColors.outline,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStepBtn extends StatelessWidget {
  const _MiniStepBtn({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KinetikColors.surfaceHigh,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 28,
          height: 28,
          child: Center(
            child: Text(
              label,
              style: KinetikTheme.monoStyle(
                size: 14,
                weight: FontWeight.w600,
                color: KinetikColors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
