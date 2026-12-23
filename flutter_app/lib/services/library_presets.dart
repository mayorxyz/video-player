import '../core/types/media.dart';

/// Real equaliser presets and default settings (no mock/demo media items).
const List<EqualiserPreset> kEqualiserPresets = [
  EqualiserPreset(id: 'flat', name: 'Flat', bands: [0, 0, 0, 0, 0]),
  EqualiserPreset(id: 'bass', name: 'Bass boost', bands: [5.5, 3.5, 0, 0.5, 1.5]),
  EqualiserPreset(id: 'vocal', name: 'Vocal clarity', bands: [-2, 0.5, 4, 3, -1]),
  EqualiserPreset(id: 'cinema', name: 'Cinema', bands: [4.5, 1.5, -1, 2.5, 4]),
  EqualiserPreset(id: 'late-night', name: 'Late night', bands: [-3, -1, 2.5, 1, -2.5]),
  EqualiserPreset(id: 'acoustic', name: 'Acoustic', bands: [2, 1.5, 0.5, 2.5, 3]),
];

const AppSettings kDefaultSettings = AppSettings();

/// Builds a hierarchical directory tree from the user's real indexed media items.
List<BrowseEntry> buildBrowseTree(List<MediaItem> items) {
  final folderMap = <String, _MutableBrowseFolder>{};

  _MutableBrowseFolder ensureFolder(String rawFolderPath) {
    final normalized = rawFolderPath
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'^/+'), '')
        .replaceAll(RegExp(r'/+$'), '');
    final key = normalized.isEmpty ? 'Library' : normalized;
    final existing = folderMap[key];
    if (existing != null) return existing;

    final parts = key.split('/');
    final name = parts.last;
    final folder = _MutableBrowseFolder(
      id: 'dir-$key',
      name: name,
      path: '/$key',
      hidden: name.startsWith('.'),
      modifiedAt: DateTime.now().millisecondsSinceEpoch,
    );
    folderMap[key] = folder;

    if (parts.length > 1) {
      final parentKey = parts.sublist(0, parts.length - 1).join('/');
      final parent = ensureFolder(parentKey);
      if (!parent.subFolders.any((f) => f.id == folder.id)) {
        parent.subFolders.add(folder);
      }
    }
    return folder;
  }

  for (final item in items) {
    final folder = ensureFolder(item.folder);
    folder.files.add(
      BrowseEntry(
        id: 'file-${item.id}',
        name: item.fileName,
        path: item.path,
        isDirectory: false,
        sizeBytes: item.sizeBytes,
        modifiedAt: item.addedAt,
        hidden: item.hidden || item.fileName.startsWith('.'),
        kind: item.kind,
        mediaId: item.id,
      ),
    );
  }

  final roots = <BrowseEntry>[];
  folderMap.forEach((key, folder) {
    if (!key.contains('/')) {
      roots.add(folder.toBrowseEntry());
    }
  });
  roots.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return roots;
}

class _MutableBrowseFolder {
  _MutableBrowseFolder({
    required this.id,
    required this.name,
    required this.path,
    required this.hidden,
    required this.modifiedAt,
  });

  final String id;
  final String name;
  final String path;
  final bool hidden;
  final int modifiedAt;
  final List<_MutableBrowseFolder> subFolders = [];
  final List<BrowseEntry> files = [];

  BrowseEntry toBrowseEntry() {
    final children = <BrowseEntry>[
      ...subFolders.map((f) => f.toBrowseEntry()),
      ...files,
    ]..sort((a, b) {
        if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return BrowseEntry(
      id: id,
      name: name,
      path: path,
      isDirectory: true,
      modifiedAt: modifiedAt,
      hidden: hidden,
      children: children,
    );
  }
}
