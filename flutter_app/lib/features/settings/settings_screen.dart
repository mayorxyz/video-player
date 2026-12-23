import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/components/custom_select.dart';
import '../../core/theme/kinetik_theme.dart';
import '../../core/types/media.dart';
import '../../core/utils/format.dart';
import '../../services/audio_engine.dart';
import '../../services/library_presets.dart';

const List<(String, String)> _shortcuts = [
  ('Space / K', 'Play or pause'),
  ('← / →', 'Seek backward / forward'),
  ('↑ / ↓', 'Volume up / down'),
  ('M', 'Mute / unmute'),
  ('F', 'Toggle fullscreen'),
  ('C', 'Toggle subtitles'),
  ('S', 'Capture screenshot'),
  ('[ / ]', 'Decrease / increase speed'),
  ('P', 'Picture-in-picture'),
  ('Esc', 'Exit player or dialog'),
];

const List<(String, String)> _licences = [
  ('Flutter', 'BSD 3-Clause — UI framework'),
  ('media_kit / libmpv', 'MIT / LGPL — Native video & audio playback engine'),
  ('lucide_icons_flutter', 'ISC License — Iconography'),
  ('google_fonts', 'Apache 2.0 — Mulish, Instrument Sans, Spline Sans Mono'),
];

const List<String> _subtitleColors = ['#E2E2E3', '#F95D1E', '#FFE082'];

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.cacheBytes,
    required this.historyCount,
    required this.onUpdateSettings,
    required this.onRescan,
    required this.onClearHistory,
    required this.onClearCache,
    required this.onAddScanFolder,
    required this.onRequestPermission,
    required this.onClearLibrary,
  });

  final AppSettings settings;
  final int cacheBytes;
  final int historyCount;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onRescan;
  final VoidCallback onClearHistory;
  final VoidCallback onClearCache;
  final VoidCallback onAddScanFolder;
  final VoidCallback onRequestPermission;
  final VoidCallback onClearLibrary;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _showLicences = false;

  void _updateBand(int idx, double value) {
    final next = List<double>.from(widget.settings.eqBands);
    while (next.length < 5) {
      next.add(0);
    }
    next[idx] = value;
    widget.onUpdateSettings(
      widget.settings.copyWith(
        eqBands: next,
        eqPresetId: 'custom',
        eqEnabled: true,
      ),
    );
  }

  Widget _buildCard({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: KinetikColors.surfaceLow,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 960;
    final twoCol = screenW >= 1024;

    final playbackCard = _buildCard(
      children: [
        Text(
          'Playback',
          style: KinetikTheme.displayStyle(size: 18, weight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _SettingRow(
          title: 'Default speed',
          description: 'Starting rate for new video and audio items',
          control: CustomSelect<double>(
            value: s.defaultSpeed,
            mono: true,
            menuMinWidth: 120,
            options: const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
                .map((r) => SelectOption(value: r, label: '${r}x'))
                .toList(),
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(defaultSpeed: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Auto-resume position',
          description: 'Return to the saved timestamp when reopening',
          control: Switch.adaptive(
            value: s.autoResume,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(autoResume: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Auto-play next item',
          description: 'Advance through the queue automatically',
          control: Switch.adaptive(
            value: s.autoPlayNext,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(autoPlayNext: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Skip interval',
          description: 'Step size for double-tap and arrow keys',
          control: CustomSelect<int>(
            value: s.skipSeconds,
            mono: true,
            menuMinWidth: 120,
            options: const [5, 10, 15, 30]
                .map((sec) => SelectOption(value: sec, label: '${sec}s'))
                .toList(),
            onChanged: (v) => widget.onUpdateSettings(
              s.copyWith(skipSeconds: v, doubleTapSkipSec: v),
            ),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Hardware decoding',
          description: 'Prefer GPU video decoding where available',
          control: Switch.adaptive(
            value: s.hardwareAcceleration,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(hardwareAcceleration: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Volume normalization',
          description: 'Smooth loudness across quiet and loud files',
          control: Switch.adaptive(
            value: s.volumeNormalization,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(volumeNormalization: v)),
          ),
        ),
      ],
    );

    final subtitlesCard = _buildCard(
      children: [
        Text(
          'Subtitles',
          style: KinetikTheme.displayStyle(size: 18, weight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _SettingRow(
          title: 'Show subtitles by default',
          control: Switch.adaptive(
            value: s.subtitleEnabled,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(subtitleEnabled: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Text size',
          control: CustomSelect<SubtitleSize>(
            value: s.subtitleSize,
            menuMinWidth: 132,
            options: const [
              SelectOption(value: SubtitleSize.small, label: 'Small'),
              SelectOption(value: SubtitleSize.medium, label: 'Medium'),
              SelectOption(value: SubtitleSize.large, label: 'Large'),
            ],
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(subtitleSize: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Default delay',
          description: 'Positive delays subtitles later',
          control: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MiniRoundBtn(
                label: '−',
                onTap: () => widget.onUpdateSettings(
                  s.copyWith(subtitleDelaySec: s.subtitleDelaySec - 0.25),
                ),
              ),
              SizedBox(
                width: 56,
                child: Text(
                  '${s.subtitleDelaySec > 0 ? '+' : ''}${s.subtitleDelaySec.toStringAsFixed(2)}s',
                  textAlign: TextAlign.center,
                  style: KinetikTheme.monoStyle(
                    size: 12,
                    color: KinetikColors.onSurface,
                  ),
                ),
              ),
              _MiniRoundBtn(
                label: '+',
                onTap: () => widget.onUpdateSettings(
                  s.copyWith(subtitleDelaySec: s.subtitleDelaySec + 0.25),
                ),
              ),
            ],
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Text colour',
          control: Row(
            mainAxisSize: MainAxisSize.min,
            children: _subtitleColors.map((hex) {
              final active = s.subtitleColorHex.toUpperCase() == hex;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: InkWell(
                  onTap: () => widget.onUpdateSettings(
                    s.copyWith(subtitleColorHex: hex),
                  ),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: parseHexColor(hex),
                      shape: BoxShape.circle,
                      border: active
                          ? Border.all(color: KinetikColors.accent, width: 2.5)
                          : null,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Background opacity',
          control: Text(
            '${(s.subtitleBackgroundOpacity * 100).round()}%',
            style: KinetikTheme.monoStyle(size: 12),
          ),
        ),
        Slider(
          value: s.subtitleBackgroundOpacity.clamp(0.0, 1.0),
          min: 0,
          max: 1,
          divisions: 20,
          onChanged: (v) =>
              widget.onUpdateSettings(s.copyWith(subtitleBackgroundOpacity: v)),
        ),
      ],
    );

    final eqCard = _buildCard(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.slidersHorizontal,
                  size: 18,
                  color: KinetikColors.accent,
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Audio & equaliser',
                      style: KinetikTheme.displayStyle(
                        size: 18,
                        weight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '5-band native libmpv parametric equaliser',
                      style: KinetikTheme.bodyStyle(
                        size: 12,
                        color: KinetikColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Switch.adaptive(
              value: s.eqEnabled,
              activeTrackColor: KinetikColors.accent,
              onChanged: (v) =>
                  widget.onUpdateSettings(s.copyWith(eqEnabled: v)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kEqualiserPresets.map((preset) {
            final active = s.eqPresetId == preset.id;
            return InkWell(
              onTap: () => widget.onUpdateSettings(
                s.copyWith(
                  eqPresetId: preset.id,
                  eqBands: List<double>.from(preset.bands),
                  eqEnabled: preset.id != 'flat' ? true : s.eqEnabled,
                ),
              ),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? KinetikColors.accent
                      : KinetikColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  preset.name,
                  style: KinetikTheme.bodyStyle(
                    size: 12,
                    weight: FontWeight.w600,
                    color: active
                        ? KinetikColors.accentOnContainer
                        : KinetikColors.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        Opacity(
          opacity: s.eqEnabled ? 1.0 : 0.5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: List.generate(kEqFrequencies.length, (idx) {
                final freq = kEqFrequencies[idx];
                final val = idx < s.eqBands.length ? s.eqBands[idx] : 0.0;
                return Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${val > 0 ? '+' : ''}${val.toStringAsFixed(1)}',
                        style: KinetikTheme.monoStyle(
                          size: 10.5,
                          color: KinetikColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 128,
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Slider(
                            value: val.clamp(-12.0, 12.0),
                            min: -12,
                            max: 12,
                            divisions: 48,
                            onChanged: (v) => _updateBand(idx, v),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        freq >= 1000 ? '${freq ~/ 1000}k' : '$freq',
                        style: KinetikTheme.monoStyle(
                          size: 11,
                          color: KinetikColors.outline,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );

    final libraryCard = _buildCard(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Library',
              style: KinetikTheme.displayStyle(
                size: 18,
                weight: FontWeight.w700,
              ),
            ),
            _SmallPillBtn(
              icon: LucideIcons.refreshCw,
              label: 'Rescan',
              onTap: widget.onRescan,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _SettingRow(
          title: 'Show hidden files',
          description: 'Include dot-prefixed folders and files',
          control: Switch.adaptive(
            value: s.showHiddenFiles,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(showHiddenFiles: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Auto-scan on launch',
          control: Switch.adaptive(
            value: s.autoScanOnStart,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(autoScanOnStart: v)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Watched folders',
              style: KinetikTheme.bodyStyle(
                size: 12.5,
                weight: FontWeight.w600,
                color: KinetikColors.onSurfaceVariant,
              ),
            ),
            TextButton.icon(
              onPressed: widget.onAddScanFolder,
              icon: const Icon(
                LucideIcons.folderPlus,
                size: 14,
                color: KinetikColors.accent,
              ),
              label: Text(
                'Add folder',
                style: KinetikTheme.bodyStyle(
                  size: 12,
                  weight: FontWeight.w600,
                  color: KinetikColors.accent,
                ),
              ),
            ),
          ],
        ),
        if (s.scanFolders.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'No folders added yet.',
              style: KinetikTheme.bodyStyle(
                size: 12,
                color: KinetikColors.outline,
              ),
            ),
          )
        else
          for (final folder in s.scanFolders)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: KinetikColors.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      folder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KinetikTheme.monoStyle(
                        size: 12,
                        color: KinetikColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 14),
                    color: KinetikColors.outline,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => widget.onUpdateSettings(
                      s.copyWith(
                        scanFolders: s.scanFolders
                            .where((f) => f != folder)
                            .toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );

    final gesturesCard = _buildCard(
      children: [
        Text(
          'Gestures & appearance',
          style: KinetikTheme.displayStyle(size: 18, weight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _SettingRow(
          title: 'Touch gestures',
          description: 'Swipe for brightness, volume, and seek',
          control: Switch.adaptive(
            value: s.touchGesturesEnabled,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(touchGesturesEnabled: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Compact list rows',
          control: Switch.adaptive(
            value: s.compactListRows,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(compactListRows: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Show thumbnails in list',
          control: Switch.adaptive(
            value: s.showThumbnailsInList,
            activeTrackColor: KinetikColors.accent,
            onChanged: (v) =>
                widget.onUpdateSettings(s.copyWith(showThumbnailsInList: v)),
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Mouse wheel volume step',
          control: Text(
            '${s.mouseWheelVolumeStep}%',
            style: KinetikTheme.monoStyle(size: 12),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: KinetikColors.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.keyboard,
                    size: 14,
                    color: KinetikColors.accent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Keyboard shortcuts',
                    style: KinetikTheme.bodyStyle(
                      size: 12.5,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: _shortcuts.map((pair) {
                  return SizedBox(
                    width: screenW >= 640 ? 210 : double.infinity,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          pair.$1,
                          style: KinetikTheme.monoStyle(
                            size: 11.5,
                            color: KinetikColors.onSurface,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pair.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: KinetikTheme.bodyStyle(
                              size: 11.5,
                              color: KinetikColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );

    final dataCard = _buildCard(
      children: [
        Text(
          'History, cache & permissions',
          style: KinetikTheme.displayStyle(size: 18, weight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _SettingRow(
          title: 'Storage access',
          description: 'Current state: ${s.storagePermissionState.name}',
          control: _SmallPillBtn(
            icon: LucideIcons.shield,
            label: s.storagePermissionState == PermissionStateValue.granted
                ? 'Verify'
                : 'Allow',
            iconColor: KinetikColors.accent,
            onTap: widget.onRequestPermission,
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Playback history',
          description: '${widget.historyCount} saved resume positions',
          control: _SmallPillBtn(
            label: 'Clear',
            onTap: widget.onClearHistory,
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Thumbnail & metadata cache',
          description: formatBytes(widget.cacheBytes),
          control: _SmallPillBtn(
            icon: LucideIcons.trash2,
            label: 'Clear cache',
            onTap: widget.onClearCache,
          ),
        ),
        const _RowDivider(),
        _SettingRow(
          title: 'Reset library index',
          description: 'Remove indexed items from app (files stay on disk)',
          control: _SmallPillBtn(
            label: 'Clear',
            onTap: widget.onClearLibrary,
          ),
        ),
      ],
    );

    final aboutCard = _buildCard(
      children: [
        Text(
          'About',
          style: KinetikTheme.displayStyle(size: 18, weight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _SettingRow(
          title: 'Kinetik Player',
          description: 'Version 1.0.0 · Dark obsidian edition',
          control: Text(
            'Flutter · Native',
            style: KinetikTheme.monoStyle(
              size: 12,
              color: KinetikColors.outline,
            ),
          ),
        ),
        const _RowDivider(),
        const _SettingRow(
          title: 'Playback engine',
          description: 'media_kit (libmpv) + 5-band parametric EQ',
          control: SizedBox.shrink(),
        ),
        const _RowDivider(),
        InkWell(
          onTap: () => setState(() => _showLicences = !_showLicences),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Open-source licences',
                  style: KinetikTheme.bodyStyle(
                    size: 14,
                    weight: FontWeight.w600,
                  ),
                ),
                AnimatedRotation(
                  turns: _showLicences ? 0.25 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: const Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: KinetikColors.outline,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showLicences)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: KinetikColors.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _licences.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.$1,
                        style: KinetikTheme.bodyStyle(
                          size: 12.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        entry.$2,
                        style: KinetikTheme.bodyStyle(
                          size: 12,
                          color: KinetikColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Settings',
          style: KinetikTheme.displayStyle(
            size: isWide ? 36 : 28,
            weight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Playback, subtitles, equaliser, library indexing, and preferences',
          style: KinetikTheme.bodyStyle(
            size: 13.5,
            color: KinetikColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        if (twoCol) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: playbackCard),
              const SizedBox(width: 20),
              Expanded(child: subtitlesCard),
            ],
          ),
          const SizedBox(height: 20),
          eqCard,
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: libraryCard),
              const SizedBox(width: 20),
              Expanded(child: gesturesCard),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: dataCard),
              const SizedBox(width: 20),
              Expanded(child: aboutCard),
            ],
          ),
        ] else ...[
          playbackCard,
          const SizedBox(height: 18),
          subtitlesCard,
          const SizedBox(height: 18),
          eqCard,
          const SizedBox(height: 18),
          libraryCard,
          const SizedBox(height: 18),
          gesturesCard,
          const SizedBox(height: 18),
          dataCard,
          const SizedBox(height: 18),
          aboutCard,
        ],
      ],
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.control,
    this.description,
  });

  final String title;
  final String? description;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: KinetikTheme.bodyStyle(
                    size: 14,
                    weight: FontWeight.w600,
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    description!,
                    style: KinetikTheme.bodyStyle(
                      size: 12,
                      color: KinetikColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 14),
          control,
        ],
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      color: KinetikColors.outlineVariant.withValues(alpha: 0.2),
    );
  }
}

class _SmallPillBtn extends StatelessWidget {
  const _SmallPillBtn({
    required this.label,
    required this.onTap,
    this.icon,
    this.iconColor = KinetikColors.onSurface,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KinetikColors.surfaceHigh,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        hoverColor: KinetikColors.surfaceHighest,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13.5, color: iconColor),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: KinetikTheme.bodyStyle(
                  size: 12,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniRoundBtn extends StatelessWidget {
  const _MiniRoundBtn({required this.label, required this.onTap});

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
