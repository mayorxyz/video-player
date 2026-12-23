import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/kinetik_theme.dart';
import '../types/media.dart';
import '../utils/format.dart';

class _ModalFrame extends StatelessWidget {
  const _ModalFrame({
    required this.title,
    required this.onClose,
    required this.child,
  });

  final String title;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.90;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 448, maxHeight: maxH),
        child: Container(
          decoration: BoxDecoration(
            color: KinetikColors.surfaceContainer,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 48,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: KinetikTheme.displayStyle(
                          size: 18,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    InkWell(
                      onTap: onClose,
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(
                          LucideIcons.x,
                          size: 16,
                          color: KinetikColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.description,
    this.confirmLabel = 'Delete',
    this.destructive = true,
    required this.onConfirm,
    required this.onCancel,
  });

  final String title;
  final String description;
  final String confirmLabel;
  final bool destructive;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return _ModalFrame(
      title: title,
      onClose: onCancel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            description,
            style: KinetikTheme.bodyStyle(
              size: 14,
              color: KinetikColors.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              _SecondaryPillButton(label: 'Cancel', onPressed: onCancel),
              _PrimaryPillButton(
                label: confirmLabel,
                background: destructive
                    ? KinetikColors.errorContainer
                    : KinetikColors.accent,
                foreground: destructive
                    ? KinetikColors.onErrorContainer
                    : KinetikColors.accentOnContainer,
                onPressed: onConfirm,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class RenameDialog extends StatefulWidget {
  const RenameDialog({
    super.key,
    required this.initialValue,
    required this.onSave,
    required this.onCancel,
  });

  final String initialValue;
  final ValueChanged<String> onSave;
  final VoidCallback onCancel;

  @override
  State<RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<RenameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isNotEmpty) widget.onSave(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return _ModalFrame(
      title: 'Rename item',
      onClose: widget.onCancel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Display title',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w500,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            autofocus: true,
            onSubmitted: (_) => _submit(),
            style: KinetikTheme.bodyStyle(size: 14),
            decoration: const InputDecoration(
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              _SecondaryPillButton(label: 'Cancel', onPressed: widget.onCancel),
              _PrimaryPillButton(label: 'Save', onPressed: _submit),
            ],
          ),
        ],
      ),
    );
  }
}

class MediaInfoDialog extends StatelessWidget {
  const MediaInfoDialog({
    super.key,
    required this.item,
    required this.onClose,
  });

  final MediaItem item;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      ('File name', item.fileName),
      ('Location', item.path),
      ('Duration', formatTime(item.duration)),
      ('File size', formatBytes(item.sizeBytes)),
      (
        'Source',
        item.sourceType == MediaSourceType.url
            ? 'Network stream'
            : 'Local file',
      ),
    ];

    if (item.kind == MediaKind.video) {
      if (item.width != null && item.height != null) {
        rows.add((
          'Resolution',
          '${item.width} × ${item.height} (${formatResolution(item.width, item.height)})',
        ));
      }
      if (item.fps != null) {
        rows.add(('Frame rate', '${item.fps!.toStringAsFixed(0)} fps'));
      }
      if (item.codec != null && item.codec!.isNotEmpty) {
        rows.add(('Video codec', item.codec!));
      }
      if (item.bitrateKbps != null && item.bitrateKbps! > 0) {
        rows.add(('Bitrate', formatBitrate(item.bitrateKbps)));
      }
      rows.add((
        'Subtitles',
        item.subtitles.isNotEmpty
            ? item.subtitles.map((s) => s.label).join(', ')
            : 'None',
      ));
    } else {
      if (item.artist != null && item.artist!.isNotEmpty) {
        rows.add(('Artist', item.artist!));
      }
      if (item.album != null && item.album!.isNotEmpty) {
        rows.add(('Album', item.album!));
      }
      if (item.year != null) {
        rows.add(('Year', item.year.toString()));
      }
      if (item.codec != null && item.codec!.isNotEmpty) {
        rows.add(('Format', item.codec!));
      }
      if (item.sampleRateHz != null && item.sampleRateHz! > 0) {
        rows.add((
          'Sample rate',
          '${(item.sampleRateHz! / 1000).toStringAsFixed(1)} kHz',
        ));
      }
      if (item.bitrateKbps != null && item.bitrateKbps! > 0) {
        rows.add(('Bitrate', formatBitrate(item.bitrateKbps)));
      }
    }

    return _ModalFrame(
      title: 'Media info',
      onClose: onClose,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rows[i].$1,
                    style: KinetikTheme.bodyStyle(
                      size: 13.5,
                      color: KinetikColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SelectableText(
                      rows[i].$2,
                      textAlign: TextAlign.right,
                      style: KinetikTheme.monoStyle(
                        size: 12,
                        color: KinetikColors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (i < rows.length - 1)
              Divider(
                height: 1,
                color: KinetikColors.outlineVariant.withValues(alpha: 0.25),
              ),
          ],
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: _SecondaryPillButton(label: 'Done', onPressed: onClose),
          ),
        ],
      ),
    );
  }
}

class NetworkUrlDialog extends StatefulWidget {
  const NetworkUrlDialog({
    super.key,
    required this.onOpenUrl,
    required this.onCancel,
  });

  final void Function(String url, String? title) onOpenUrl;
  final VoidCallback onCancel;

  @override
  State<NetworkUrlDialog> createState() => _NetworkUrlDialogState();
}

class _NetworkUrlDialogState extends State<NetworkUrlDialog> {
  final _urlCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _urlCtrl.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      setState(() => _error = 'Enter a valid HTTP or HTTPS media URL.');
      return;
    }
    final title = _titleCtrl.text.trim();
    widget.onOpenUrl(raw, title.isEmpty ? null : title);
  }

  @override
  Widget build(BuildContext context) {
    return _ModalFrame(
      title: 'Open network URL',
      onClose: widget.onCancel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Stream or file URL',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w500,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _urlCtrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            style: KinetikTheme.monoStyle(size: 12),
            decoration: const InputDecoration(
              hintText: 'https://example.com/video.mp4',
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Title (optional)',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w500,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _titleCtrl,
            onSubmitted: (_) => _submit(),
            style: KinetikTheme.bodyStyle(size: 14),
            decoration: const InputDecoration(
              hintText: 'Custom stream title',
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: KinetikTheme.bodyStyle(
                size: 12,
                weight: FontWeight.w500,
                color: KinetikColors.error,
              ),
            ),
          ],
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              _SecondaryPillButton(label: 'Cancel', onPressed: widget.onCancel),
              _PrimaryPillButton(label: 'Play stream', onPressed: _submit),
            ],
          ),
        ],
      ),
    );
  }
}

class CreatePlaylistDialog extends StatefulWidget {
  const CreatePlaylistDialog({
    super.key,
    required this.onCreate,
    required this.onCancel,
  });

  final void Function(String name, String description) onCreate;
  final VoidCallback onCancel;

  @override
  State<CreatePlaylistDialog> createState() => _CreatePlaylistDialogState();
}

class _CreatePlaylistDialogState extends State<CreatePlaylistDialog> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    widget.onCreate(name, _descCtrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = _nameCtrl.text.trim().isNotEmpty;
    return _ModalFrame(
      title: 'New playlist',
      onClose: widget.onCancel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Name',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w500,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            style: KinetikTheme.bodyStyle(size: 14),
            decoration: const InputDecoration(
              hintText: 'Evening mix',
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Description (optional)',
            style: KinetikTheme.bodyStyle(
              size: 12,
              weight: FontWeight.w500,
              color: KinetikColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _descCtrl,
            onSubmitted: (_) => _submit(),
            style: KinetikTheme.bodyStyle(size: 14),
            decoration: const InputDecoration(
              hintText: 'Short note about this playlist',
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              _SecondaryPillButton(label: 'Cancel', onPressed: widget.onCancel),
              _PrimaryPillButton(
                label: 'Create',
                enabled: canCreate,
                onPressed: canCreate ? _submit : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrimaryPillButton extends StatelessWidget {
  const _PrimaryPillButton({
    required this.label,
    required this.onPressed,
    this.background,
    this.foreground,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? background;
  final Color? foreground;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: Material(
        color: background ?? KinetikColors.accent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text(
              label,
              style: KinetikTheme.bodyStyle(
                size: 13.5,
                weight: FontWeight.w600,
                color: foreground ?? KinetikColors.accentOnContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryPillButton extends StatelessWidget {
  const _SecondaryPillButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KinetikColors.surfaceHigh,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        hoverColor: KinetikColors.surfaceHighest,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: KinetikTheme.bodyStyle(
              size: 13.5,
              weight: FontWeight.w600,
              color: KinetikColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
