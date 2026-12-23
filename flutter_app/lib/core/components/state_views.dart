import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/kinetik_theme.dart';

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.label = 'Scanning library...'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: KinetikColors.accent,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: KinetikTheme.bodyStyle(
                size: 14,
                weight: FontWeight.w500,
                color: KinetikColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
      decoration: BoxDecoration(
        color: KinetikColors.surfaceLow,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: KinetikColors.surfaceHigh,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              LucideIcons.folderOpen,
              color: KinetikColors.onSurfaceVariant,
              size: 24,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: KinetikTheme.displayStyle(size: 18),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: KinetikTheme.bodyStyle(
                size: 14,
                color: KinetikColors.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
          if (actionLabel != null || secondaryLabel != null) ...[
            const SizedBox(height: 22),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                if (actionLabel != null && onAction != null)
                  ElevatedButton(
                    onPressed: onAction,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KinetikColors.accent,
                      foregroundColor: KinetikColors.accentOnContainer,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    child: Text(
                      actionLabel!,
                      style: KinetikTheme.bodyStyle(
                        size: 14,
                        weight: FontWeight.w600,
                        color: KinetikColors.accentOnContainer,
                      ),
                    ),
                  ),
                if (secondaryLabel != null && onSecondary != null)
                  ElevatedButton(
                    onPressed: onSecondary,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KinetikColors.surfaceHigh,
                      foregroundColor: KinetikColors.onSurface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    child: Text(
                      secondaryLabel!,
                      style: KinetikTheme.bodyStyle(
                        size: 14,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class PermissionDeniedState extends StatelessWidget {
  const PermissionDeniedState({
    super.key,
    required this.onRequestAgain,
    this.onUseFallback,
  });

  final VoidCallback onRequestAgain;
  final VoidCallback? onUseFallback;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
      decoration: BoxDecoration(
        color: KinetikColors.surfaceLow,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: KinetikColors.errorContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              LucideIcons.folderLock,
              color: KinetikColors.onErrorContainer,
              size: 24,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Storage access denied',
            textAlign: TextAlign.center,
            style: KinetikTheme.displayStyle(size: 18),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              'Kinetik Player needs folder read permission to scan and index local videos and audio files. No media leaves your device.',
              textAlign: TextAlign.center,
              style: KinetikTheme.bodyStyle(
                size: 14,
                color: KinetikColors.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton(
                onPressed: onRequestAgain,
                style: ElevatedButton.styleFrom(
                  backgroundColor: KinetikColors.accent,
                  foregroundColor: KinetikColors.accentOnContainer,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
                child: Text(
                  'Allow folder access',
                  style: KinetikTheme.bodyStyle(
                    size: 14,
                    weight: FontWeight.w600,
                    color: KinetikColors.accentOnContainer,
                  ),
                ),
              ),
              if (onUseFallback != null)
                ElevatedButton(
                  onPressed: onUseFallback,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KinetikColors.surfaceHigh,
                    foregroundColor: KinetikColors.onSurface,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: const StadiumBorder(),
                    elevation: 0,
                  ),
                  child: Text(
                    'Choose files instead',
                    style: KinetikTheme.bodyStyle(size: 14, weight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Unable to play file',
    this.description = 'This media format or stream URL could not be decoded by the player.',
    this.onAction,
    this.actionLabel = 'Close',
  });

  final String title;
  final String description;
  final VoidCallback? onAction;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: KinetikColors.errorContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              LucideIcons.triangleAlert,
              color: KinetikColors.onErrorContainer,
              size: 24,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: KinetikTheme.displayStyle(size: 18),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: KinetikTheme.bodyStyle(
                size: 14,
                color: KinetikColors.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: KinetikColors.surfaceHigh,
                foregroundColor: KinetikColors.onSurface,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              child: Text(
                actionLabel,
                style: KinetikTheme.bodyStyle(size: 14, weight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
