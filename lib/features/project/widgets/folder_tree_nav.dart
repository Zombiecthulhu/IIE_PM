import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/document_folder.dart';

/// Visual indent steps for a folder in a tree dropdown (0 = top-level row).
int folderTreeIndent(List<DocumentFolder> all, int folderId) {
  final path = all.pathLabelsFor(folderId);
  if (path.length <= 1) return 0;
  return path.length - 1;
}

/// Folder whose path equals [labels] exactly, or null if none match.
int? folderIdForExactPath(List<DocumentFolder> folders, List<String> labels) {
  if (labels.isEmpty) return null;
  for (final f in folders) {
    final p = folders.pathLabelsFor(f.id);
    if (p.length != labels.length) continue;
    var ok = true;
    for (var i = 0; i < labels.length; i++) {
      if (p[i] != labels[i]) {
        ok = false;
        break;
      }
    }
    if (ok) return f.id;
  }
  return null;
}

/// Left rail: All items + nested folders (same project tree as Documents).
class ProjectFolderSidebar extends StatelessWidget {
  const ProjectFolderSidebar({
    super.key,
    required this.folders,
    required this.selectedId,
    required this.onSelect,
    required this.onNewFolder,
  });

  final List<DocumentFolder> folders;
  final int? selectedId;
  final ValueChanged<int?> onSelect;
  final VoidCallback onNewFolder;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
          child: Row(
            children: [
              const Icon(Icons.account_tree_outlined,
                  size: 16, color: AppColors.navy),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Folders',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'New folder',
                icon: const Icon(Icons.add, size: 18),
                visualDensity: VisualDensity.compact,
                onPressed: onNewFolder,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 6),
            children: [
              _sideTile(
                label: 'All items',
                icon: Icons.layers_outlined,
                selected: selectedId == null,
                depth: 0,
                onTap: () => onSelect(null),
              ),
              ..._treeTiles(folders, selectedId, onSelect, 0),
            ],
          ),
        ),
      ],
    );
  }

  static List<Widget> _treeTiles(
    List<DocumentFolder> all,
    int? selectedId,
    ValueChanged<int?> onSelect,
    int parentId,
  ) {
    final out = <Widget>[];
    for (final f in all.childrenOf(parentId)) {
      final depth = folderTreeIndent(all, f.id);
      out.add(
        _sideTile(
          label: f.name,
          icon: Icons.folder_outlined,
          selected: selectedId == f.id,
          depth: depth,
          onTap: () => onSelect(f.id),
        ),
      );
      out.addAll(_treeTiles(all, selectedId, onSelect, f.id));
    }
    return out;
  }

  static Widget _sideTile({
    required String label,
    required IconData icon,
    required bool selected,
    required int depth,
    required VoidCallback onTap,
  }) {
    return Material(
      color:
          selected ? AppColors.navy.withValues(alpha: 0.12) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8 + depth * 12.0, 6, 8, 6),
          child: Row(
            children: [
              Icon(icon,
                  size: 16,
                  color: selected ? AppColors.navy : AppColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.navy : AppColors.textPrimary,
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

/// Compact folder picker for narrow layouts.
class ProjectFolderScopeDropdown extends StatelessWidget {
  const ProjectFolderScopeDropdown({
    super.key,
    required this.folders,
    required this.value,
    required this.onChanged,
  });

  final List<DocumentFolder> folders;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = <DropdownMenuItem<int?>>[
      const DropdownMenuItem<int?>(
        value: null,
        child: Text('All items', style: TextStyle(fontSize: 12)),
      ),
    ];
    void walk(int parentId) {
      for (final f in folders.childrenOf(parentId)) {
        items.add(
          DropdownMenuItem<int?>(
            value: f.id,
            child: Text(
              '${'  ' * folderTreeIndent(folders, f.id)}${f.name}',
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
        walk(f.id);
      }
    }

    walk(0);

    return DropdownButtonFormField<int?>(
      value: value,
      decoration: const InputDecoration(
        labelText: 'Folder',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      items: items,
      onChanged: onChanged,
    );
  }
}

/// Horizontal breadcrumb: optional "All items" escape when scoped, then path segments.
class FolderScopeBreadcrumb extends StatelessWidget {
  const FolderScopeBreadcrumb({
    super.key,
    required this.folders,
    required this.scopeId,
    required this.onScope,
  });

  final List<DocumentFolder> folders;
  final int? scopeId;
  final ValueChanged<int?> onScope;

  @override
  Widget build(BuildContext context) {
    final path =
        scopeId == null ? <String>[] : folders.pathLabelsFor(scopeId!);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (scopeId != null) ...[
            _crumb(
              label: 'All items',
              active: false,
              onTap: () => onScope(null),
            ),
            _chevron,
          ],
          for (var i = 0; i < path.length; i++) ...[
            if (i > 0) _chevron,
            _crumb(
              label: path[i],
              active: i == path.length - 1,
              onTap: i == path.length - 1
                  ? null
                  : () {
                      final id = folderIdForExactPath(
                        folders,
                        path.sublist(0, i + 1),
                      );
                      if (id != null) onScope(id);
                    },
            ),
          ],
          if (scopeId == null)
            _crumb(
              label: 'All items',
              active: true,
              onTap: null,
            ),
        ],
      ),
    );
  }

  static const _chevron = Padding(
    padding: EdgeInsets.symmetric(horizontal: 4),
    child: Icon(Icons.chevron_right,
        size: 16, color: AppColors.textSecondary),
  );

  Widget _crumb({
    required String label,
    required bool active,
    required VoidCallback? onTap,
  }) {
    final child = Text(
      label,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 12,
        color: active ? AppColors.navy : AppColors.textSecondary,
      ),
    );
    if (onTap == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: child,
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: child,
      ),
    );
  }
}
