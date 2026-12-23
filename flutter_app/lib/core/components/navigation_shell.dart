import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/kinetik_theme.dart';
import '../types/media.dart';

class _NavEntry {
  const _NavEntry(this.tab, this.label, this.icon);
  final NavTab tab;
  final String label;
  final IconData icon;
}

const _navItems = <_NavEntry>[
  _NavEntry(NavTab.video, 'Video', LucideIcons.film),
  _NavEntry(NavTab.audio, 'Audio', LucideIcons.music),
  _NavEntry(NavTab.downloads, 'Downloads', LucideIcons.download),
  _NavEntry(NavTab.browse, 'Browse', LucideIcons.folderSearch),
  _NavEntry(NavTab.settings, 'Settings', LucideIcons.settings),
];

/// Responsive navigation shell mirroring `NavigationShell.tsx`:
/// - Desktop/tablet (`>= 768px`): left sidebar with compact landscape spacing
/// - Mobile (`< 768px`): 5-column bottom navigation bar
/// - Docks optional [miniPlayer] cleanly above bottom navigation.
class NavigationShell extends StatelessWidget {
  const NavigationShell({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    required this.onOpenFiles,
    required this.child,
    this.miniPlayer,
  });

  final NavTab activeTab;
  final ValueChanged<NavTab> onSelectTab;
  final VoidCallback onOpenFiles;
  final Widget child;
  final Widget? miniPlayer;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isDesktop = size.width >= 768;
    final compactHeight = size.height <= 500;
    final veryShort = size.height <= 460;
    final sidebarWidth = size.width >= 1024 ? 256.0 : 224.0;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;
    final hasMini = miniPlayer != null;

    if (isDesktop) {
      return Scaffold(
        backgroundColor: KinetikColors.surfaceBase,
        body: Row(
          children: [
            Container(
              width: sidebarWidth,
              decoration: BoxDecoration(
                color: KinetikColors.surfaceLowest,
                border: Border(
                  right: BorderSide(
                    color: KinetikColors.outlineVariant.withValues(alpha: 0.2),
                  ),
                ),
              ),
              child: SafeArea(
                right: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactHeight ? 12 : 16,
                    vertical: compactHeight ? 12 : 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: KinetikColors.accent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                LucideIcons.play,
                                size: 15,
                                color: KinetikColors.accentOnContainer,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Kinetik Player',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KinetikTheme.displayStyle(
                                  size: compactHeight ? 16 : 18,
                                  weight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: compactHeight ? 12 : 32),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            children: _navItems.map((entry) {
                              final active = entry.tab == activeTab;
                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom: compactHeight ? 2 : 4,
                                ),
                                child: Material(
                                  color: active
                                      ? KinetikColors.surfaceHigh
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(16),
                                  child: InkWell(
                                    onTap: () => onSelectTab(entry.tab),
                                    borderRadius: BorderRadius.circular(16),
                                    hoverColor: active
                                        ? KinetikColors.surfaceHigh
                                        : KinetikColors.surfaceLow,
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: compactHeight ? 8 : 12,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            entry.icon,
                                            size: 18,
                                            color: active
                                                ? KinetikColors.accent
                                                : KinetikColors.outline,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              entry.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: KinetikTheme.bodyStyle(
                                                size:
                                                    compactHeight ? 12.5 : 14,
                                                weight: FontWeight.w600,
                                                color: active
                                                    ? KinetikColors.onSurface
                                                    : KinetikColors
                                                        .onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.only(top: compactHeight ? 10 : 16),
                        margin: EdgeInsets.only(top: compactHeight ? 8 : 16),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: KinetikColors.outlineVariant
                                  .withValues(alpha: 0.2),
                            ),
                          ),
                        ),
                        child: Material(
                          color: KinetikColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            onTap: onOpenFiles,
                            borderRadius: BorderRadius.circular(999),
                            hoverColor: KinetikColors.surfaceHighest,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: compactHeight ? 8 : 11,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    LucideIcons.plus,
                                    size: 16,
                                    color: KinetikColors.accent,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Open media',
                                    style: KinetikTheme.bodyStyle(
                                      size: compactHeight ? 12.5 : 13.5,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SafeArea(
                      left: false,
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          32,
                          veryShort ? 16 : 32,
                          32,
                          hasMini ? 104 : 36,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1160),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (hasMini)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: (veryShort ? 10 : 16) + bottomSafe,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: miniPlayer!,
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

    // Mobile layout
    final navHeight = veryShort ? 48.0 : 64.0;
    return Scaffold(
      backgroundColor: KinetikColors.surfaceBase,
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  veryShort ? 14 : 20,
                  16,
                  navHeight + bottomSafe + (hasMini ? 88 : 24),
                ),
                child: child,
              ),
            ),
          ),
          if (hasMini)
            Positioned(
              left: 12,
              right: 12,
              bottom: navHeight + bottomSafe + (veryShort ? 6 : 8),
              child: miniPlayer!,
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: navHeight + bottomSafe,
              padding: EdgeInsets.only(bottom: bottomSafe, left: 6, right: 6),
              decoration: BoxDecoration(
                color: KinetikColors.obsidian.withValues(alpha: 0.96),
                border: Border(
                  top: BorderSide(
                    color: KinetikColors.outlineVariant.withValues(alpha: 0.2),
                  ),
                ),
              ),
              child: Row(
                children: _navItems.map((entry) {
                  final active = entry.tab == activeTab;
                  return Expanded(
                    child: InkWell(
                      onTap: () => onSelectTab(entry.tab),
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: navHeight,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              entry.icon,
                              size: veryShort ? 16 : 20,
                              color: active
                                  ? KinetikColors.accent
                                  : KinetikColors.outline,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KinetikTheme.bodyStyle(
                                size: 10.5,
                                weight: FontWeight.w600,
                                color: active
                                    ? KinetikColors.onSurface
                                    : KinetikColors.outline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
