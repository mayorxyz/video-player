import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/components/artwork_frame.dart';
import '../../core/components/dotted_capsule_controls.dart';
import '../../core/theme/kinetik_theme.dart';
import '../../core/types/media.dart';
import '../../core/utils/format.dart';
import '../../core/utils/platform_bridge.dart';

class MiniAudioPlayer extends StatelessWidget {
  const MiniAudioPlayer({
    super.key,
    required this.item,
    required this.isPlaying,
    required this.currentTime,
    required this.duration,
    required this.onTogglePlay,
    required this.onNext,
    required this.onExpand,
    required this.onClose,
  });

  final MediaItem item;
  final bool isPlaying;
  final double currentTime;
  final double duration;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onExpand;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final progress =
        duration > 0 ? clampDouble(currentTime / duration, 0, 1) : 0.0;
    final compactH = MediaQuery.sizeOf(context).height <= 460;
    final artSize = compactH ? 36.0 : 42.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: KinetikColors.obsidian.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: KinetikColors.outlineVariant.withValues(alpha: 0.28),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: compactH ? 6 : 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: onExpand,
                        borderRadius: BorderRadius.circular(12),
                        child: Row(
                          children: [
                            SizedBox(
                              width: artSize,
                              height: artSize,
                              child: ArtworkFrame(
                                kind: MediaKind.audio,
                                thumbnailPath: item.thumbnailPath,
                                aspectRatio: 1,
                                borderRadius: 12,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KinetikTheme.bodyStyle(
                                      size: 13.5,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    item.artist?.isNotEmpty == true
                                        ? item.artist!
                                        : 'Unknown artist',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KinetikTheme.bodyStyle(
                                      size: 12,
                                      color: KinetikColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: KinetikColors.accent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: onTogglePlay,
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: compactH ? 32 : 38,
                          height: compactH ? 32 : 38,
                          child: Icon(
                            isPlaying ? LucideIcons.pause : LucideIcons.play,
                            size: 16,
                            color: KinetikColors.accentOnContainer,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: onNext,
                      tooltip: 'Next track',
                      icon: const Icon(LucideIcons.skipForward, size: 17),
                      color: KinetikColors.onSurface,
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: onClose,
                      tooltip: 'Close mini player',
                      icon: const Icon(LucideIcons.x, size: 17),
                      color: KinetikColors.outline,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 2,
                width: double.infinity,
                child: ColoredBox(
                  color: KinetikColors.surfaceHighest,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress,
                    child: const ColoredBox(color: KinetikColors.accent),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FullAudioPlayer extends StatefulWidget {
  const FullAudioPlayer({
    super.key,
    required this.item,
    required this.queue,
    required this.isPlaying,
    required this.currentTime,
    required this.duration,
    required this.shuffle,
    required this.loopMode,
    required this.onTogglePlay,
    required this.onSeek,
    required this.onPrev,
    required this.onNext,
    required this.onToggleShuffle,
    required this.onCycleLoop,
    required this.onSelectTrack,
    required this.onCollapse,
  });

  final MediaItem item;
  final List<MediaItem> queue;
  final bool isPlaying;
  final double currentTime;
  final double duration;
  final bool shuffle;
  final LoopMode loopMode;
  final VoidCallback onTogglePlay;
  final ValueChanged<double> onSeek;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToggleShuffle;
  final VoidCallback onCycleLoop;
  final ValueChanged<MediaItem> onSelectTrack;
  final VoidCallback onCollapse;

  @override
  State<FullAudioPlayer> createState() => _FullAudioPlayerState();
}

class _FullAudioPlayerState extends State<FullAudioPlayer>
    with SingleTickerProviderStateMixin {
  bool _showQueue = false;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    // Smooth visual level animation while playing (media_kit / libmpv does not
    // expose raw PCM FFT arrays directly to Dart UI isolates).
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.isPlaying) _pulseCtrl.repeat();
  }

  @override
  void didUpdateWidget(covariant FullAudioPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _pulseCtrl.repeat();
      } else {
        _pulseCtrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Widget _buildBackdrop() {
    final thumb = widget.item.thumbnailPath;
    final isNet = thumb != null && thumb.startsWith('http');
    final hasFile = thumb != null &&
        thumb.isNotEmpty &&
        !isNet &&
        localFileExists(thumb);

    if (!hasFile && !isNet) return const SizedBox.shrink();
    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: 0.22,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 48, sigmaY: 48),
              child: isNet
                  ? Image.network(thumb, fit: BoxFit.cover)
                  : buildLocalImage(thumb, fit: BoxFit.cover, cacheWidth: 320),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  KinetikColors.surfaceLowest.withValues(alpha: 0.72),
                  KinetikColors.surfaceLowest.withValues(alpha: 0.88),
                  KinetikColors.surfaceLowest,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpectrum({double height = 34}) {
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (context, _) {
        final t = _pulseCtrl.value * math.pi * 2;
        const bars = 28;
        return SizedBox(
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(bars, (i) {
              final raw = widget.isPlaying
                  ? (0.22 +
                          0.68 *
                              (0.5 +
                                  0.5 * math.sin(t + i * 0.55) *
                                      (0.65 + 0.35 * math.cos(t * 2 + i * 0.9))))
                      .clamp(0.12, 0.96)
                  : 0.1;
              final barH = math.max(3.0, raw * height);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Container(
                    height: barH,
                    decoration: BoxDecoration(
                      color: (i % 3 == 0 && widget.isPlaying)
                          ? KinetikColors.accent
                          : KinetikColors.onSurface.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }

  Widget _buildControls(bool compactH) {
    final btnSize = compactH ? 38.0 : 44.0;
    final subBtnSize = compactH ? 36.0 : 40.0;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _CircleControlButton(
          size: subBtnSize,
          tooltip: 'Shuffle',
          icon: LucideIcons.shuffle,
          color: widget.shuffle
              ? KinetikColors.accent
              : KinetikColors.onSurfaceVariant,
          onPressed: widget.onToggleShuffle,
        ),
        _CircleControlButton(
          size: btnSize,
          tooltip: 'Previous track',
          icon: LucideIcons.skipBack,
          onPressed: widget.onPrev,
        ),
        Material(
          color: KinetikColors.pillCream,
          shape: const StadiumBorder(),
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.5),
          child: InkWell(
            onTap: widget.onTogglePlay,
            customBorder: const StadiumBorder(),
            child: Container(
              height: compactH ? 40 : 48,
              constraints: BoxConstraints(minWidth: compactH ? 104 : 132),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    widget.isPlaying ? LucideIcons.pause : LucideIcons.play,
                    size: 16,
                    color: KinetikColors.accent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isPlaying ? 'Pause' : 'Play',
                    style: KinetikTheme.bodyStyle(
                      size: 14,
                      weight: FontWeight.w700,
                      color: const Color(0xFF141518),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _CircleControlButton(
          size: btnSize,
          tooltip: 'Next track',
          icon: LucideIcons.skipForward,
          onPressed: widget.onNext,
        ),
        _CircleControlButton(
          size: subBtnSize,
          tooltip: 'Loop mode',
          icon: widget.loopMode == LoopMode.one
              ? LucideIcons.repeat1
              : LucideIcons.repeat,
          color: widget.loopMode != LoopMode.off
              ? KinetikColors.accent
              : KinetikColors.onSurfaceVariant,
          onPressed: widget.onCycleLoop,
        ),
      ],
    );
  }

  Widget _buildMetaAndControls(bool landscape) {
    final compactH = MediaQuery.sizeOf(context).height <= 520;
    final veryShort = MediaQuery.sizeOf(context).height <= 360;
    final parts = <String>[
      widget.item.artist?.isNotEmpty == true
          ? widget.item.artist!
          : 'Unknown artist',
      if (widget.item.codec?.isNotEmpty == true) widget.item.codec!,
      if (widget.item.sampleRateHz != null && widget.item.sampleRateHz! > 0)
        '${(widget.item.sampleRateHz! / 1000).toStringAsFixed(widget.item.sampleRateHz! % 1000 == 0 ? 0 : 1)} kHz',
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          landscape ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Text(
          widget.item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: landscape ? TextAlign.left : TextAlign.center,
          style: KinetikTheme.displayStyle(
            size: landscape ? 20 : 22,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          parts.join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: landscape ? TextAlign.left : TextAlign.center,
          style: KinetikTheme.bodyStyle(
            size: 13,
            color: KinetikColors.onSurfaceVariant,
          ),
        ),
        if (!veryShort) ...[
          SizedBox(height: compactH ? 12 : 20),
          _buildSpectrum(height: compactH ? 24 : 36),
        ],
        SizedBox(height: compactH ? 12 : 22),
        Row(
          children: [
            Text(
              formatTimeHms(widget.currentTime),
              style: KinetikTheme.monoStyle(
                size: 11.5,
                weight: FontWeight.w600,
                color: KinetikColors.onSurface,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DottedTimelineScrubber(
                value: widget.currentTime,
                max: widget.duration,
                onChanged: widget.onSeek,
                dotCount: 10,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              formatTimeHms(widget.duration),
              style: KinetikTheme.monoStyle(
                size: 11.5,
                color: KinetikColors.outline,
              ),
            ),
          ],
        ),
        SizedBox(height: compactH ? 12 : 24),
        _buildControls(compactH),
      ],
    );
  }

  Widget _buildQueue() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Up next (${widget.queue.length})',
              style: KinetikTheme.displayStyle(
                size: 18,
                weight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: widget.queue.length,
              itemBuilder: (context, idx) {
                final track = widget.queue[idx];
                final active = track.id == widget.item.id;
                return Material(
                  color: active
                      ? KinetikColors.surfaceHigh.withValues(alpha: 0.82)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    onTap: () => widget.onSelectTrack(track),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: ArtworkFrame(
                              kind: MediaKind.audio,
                              thumbnailPath: track.thumbnailPath,
                              aspectRatio: 1,
                              borderRadius: 12,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KinetikTheme.bodyStyle(
                                    size: 14,
                                    weight: FontWeight.w600,
                                    color: active
                                        ? KinetikColors.accent
                                        : KinetikColors.onSurface,
                                  ),
                                ),
                                Text(
                                  track.artist?.isNotEmpty == true
                                      ? track.artist!
                                      : 'Unknown artist',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KinetikTheme.bodyStyle(
                                    size: 12,
                                    color: KinetikColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatTime(track.duration),
                            style: KinetikTheme.monoStyle(
                              size: 12,
                              color: KinetikColors.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final landscape = size.height <= 520;
    final artSize = landscape
        ? (size.height <= 380 ? 136.0 : 168.0)
        : (size.width >= 640 ? 310.0 : 250.0);

    return Material(
      color: KinetikColors.surfaceLowest,
      child: Stack(
        children: [
          _buildBackdrop(),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: landscape ? 8 : 14,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: widget.onCollapse,
                        tooltip: 'Minimise player',
                        icon: const Icon(LucideIcons.chevronDown, size: 22),
                        color: KinetikColors.onSurface,
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'Now playing',
                              style: KinetikTheme.bodyStyle(
                                size: 12,
                                weight: FontWeight.w600,
                                color: KinetikColors.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              widget.item.album?.isNotEmpty == true
                                  ? widget.item.album!
                                  : widget.item.folder,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KinetikTheme.bodyStyle(
                                size: 11.5,
                                color: KinetikColors.outline,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _showQueue = !_showQueue),
                        tooltip: 'Toggle queue',
                        icon: const Icon(LucideIcons.listMusic, size: 20),
                        color: _showQueue
                            ? KinetikColors.accent
                            : KinetikColors.onSurface,
                        style: _showQueue
                            ? IconButton.styleFrom(
                                backgroundColor: KinetikColors.surfaceHigh,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      4,
                      20,
                      landscape ? 12 : 24,
                    ),
                    child: _showQueue
                        ? Center(child: _buildQueue())
                        : Center(
                            child: SingleChildScrollView(
                              child: landscape
                                  ? ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 780),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            width: artSize,
                                            height: artSize,
                                            child: ArtworkFrame(
                                              kind: MediaKind.audio,
                                              thumbnailPath:
                                                  widget.item.thumbnailPath,
                                              aspectRatio: 1,
                                              borderRadius: 24,
                                            ),
                                          ),
                                          const SizedBox(width: 24),
                                          Expanded(
                                            child: _buildMetaAndControls(true),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 420),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: artSize,
                                            height: artSize,
                                            child: ArtworkFrame(
                                              kind: MediaKind.audio,
                                              thumbnailPath:
                                                  widget.item.thumbnailPath,
                                              aspectRatio: 1,
                                              borderRadius: 24,
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          _buildMetaAndControls(false),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleControlButton extends StatelessWidget {
  const _CircleControlButton({
    required this.size,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = KinetikColors.onSurface,
  });

  final double size;
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: KinetikColors.controlSurface,
        shape: const CircleBorder(
          side: BorderSide(color: KinetikColors.controlRing),
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          hoverColor: const Color(0xFF2B2E33),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }
}
