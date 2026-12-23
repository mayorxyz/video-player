import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/kinetik_theme.dart';
import '../types/media.dart';

class ArtworkFrame extends StatelessWidget {
  const ArtworkFrame({
    super.key,
    required this.kind,
    this.thumbnailPath,
    this.aspectRatio = 16 / 9,
    this.borderRadius = 16,
    this.progress,
    this.overlay,
  });

  final MediaKind kind;
  final String? thumbnailPath;
  final double aspectRatio;
  final double borderRadius;
  final double? progress; // 0..1
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final hasFile = thumbnailPath != null &&
        thumbnailPath!.isNotEmpty &&
        !thumbnailPath!.startsWith('http') &&
        File(thumbnailPath!).existsSync();
    final isNetwork = thumbnailPath != null && thumbnailPath!.startsWith('http');

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isNetwork)
              Image.network(
                thumbnailPath!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _FallbackArt(kind: kind),
              )
            else if (hasFile)
              Image.file(
                File(thumbnailPath!),
                fit: BoxFit.cover,
                cacheWidth: 480,
                errorBuilder: (_, __, ___) => _FallbackArt(kind: kind),
              )
            else
              _FallbackArt(kind: kind),
            if (overlay != null) overlay!,
            if (progress != null && progress! > 0 && progress! < 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: ColoredBox(
                  color: KinetikColors.playerBlack.withValues(alpha: 0.6),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress!.clamp(0.02, 1.0),
                    child: const ColoredBox(color: KinetikColors.accent),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FallbackArt extends StatelessWidget {
  const _FallbackArt({required this.kind});

  final MediaKind kind;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            KinetikColors.surfaceHigh,
            KinetikColors.surfaceContainer,
            KinetikColors.surfaceLowest,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          kind == MediaKind.video ? LucideIcons.film : LucideIcons.music,
          size: 32,
          color: KinetikColors.outline,
        ),
      ),
    );
  }
}
