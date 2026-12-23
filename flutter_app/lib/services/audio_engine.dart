import 'package:media_kit/media_kit.dart';

/// Center frequencies (Hz) for the 5-band equalizer matching src/services/audioEngine.ts.
const List<int> kEqFrequencies = [60, 230, 910, 3600, 14000];

/// Applies equalizer, volume normalization, and VLC-style 0–200% boost directly
/// through media_kit's underlying libmpv native platform properties.
class KinetikAudioEngine {
  KinetikAudioEngine._();

  static final KinetikAudioEngine instance = KinetikAudioEngine._();

  bool _eqEnabled = false;
  List<double> _eqBands = const [0, 0, 0, 0, 0];
  bool _volumeNormalization = false;
  double _targetVolume = 0.8; // 0.0 .. 2.0 (0% .. 200%)
  bool _muted = false;

  Future<void> applyToPlayer(Player player) async {
    final platform = player.platform;
    final mpvVolume = _muted ? 0.0 : (_targetVolume.clamp(0.0, 2.0) * 100.0);
    await player.setVolume(mpvVolume);

    if (platform is NativePlayer) {
      await platform.setProperty('volume-max', '200');
      await platform.setProperty('af', _buildAudioFilterString());
    }
  }

  Future<void> setVolume(Player player, double volume, bool muted) async {
    _targetVolume = volume.clamp(0.0, 2.0);
    _muted = muted;
    final platform = player.platform;
    if (platform is NativePlayer) {
      await platform.setProperty('volume-max', '200');
    }
    await player.setVolume(_muted ? 0.0 : _targetVolume * 100.0);
  }

  Future<void> setEq(
    Player? player, {
    required bool enabled,
    required List<double> bands,
    bool volumeNormalization = false,
  }) async {
    _eqEnabled = enabled;
    _eqBands = bands.length == 5 ? List<double>.from(bands) : const [0, 0, 0, 0, 0];
    _volumeNormalization = volumeNormalization;
    if (player != null) {
      await applyToPlayer(player);
    }
  }

  String _buildAudioFilterString() {
    final filters = <String>[];

    if (_eqEnabled) {
      // Build mpv/libavfilter 5-band parametric equalizer chain.
      for (var i = 0; i < kEqFrequencies.length; i++) {
        final gain = _eqBands[i].clamp(-12.0, 12.0);
        if (gain.abs() < 0.05) continue;
        final freq = kEqFrequencies[i];
        filters.add(
          'lavfi=[equalizer=f=$freq:width_type=o:width=1.4:g=${gain.toStringAsFixed(1)}]',
        );
      }
    }

    if (_volumeNormalization) {
      filters.add('lavfi=[dynaudnorm=f=150:g=15]');
    } else if (_targetVolume > 1.01) {
      // Gentle soft limiter when VLC-style 100–200% boost is active
      filters.add('lavfi=[alimiter=limit=0.95:attack=3:release=120]');
    }

    return filters.join(',');
  }
}
