import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import 'document_folder_sheet.dart';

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

/// Expandable folder tree with context menus and document drop targets.
class ProjectFolderTree extends ConsumerStatefulWidget {
  const ProjectFolderTree({
    super.key,
    required this.project,
    required this.folders,
    required this.documents,
    required this.selectedId,
    required this.onSelect,
    required this.onNewFolder,
    required this.onDocumentDropped,
    this.scrollController,
    this.startCollapsed = false,
  });

  final Project project;
  final List<DocumentFolder> folders;
  final List<Document> documents;
  final int? selectedId;
  final ValueChanged<int?> onSelect;
  final VoidCallback onNewFolder;
  final Future<void> Function(Document doc, int? folderId) onDocumentDropped;
  final ScrollController? scrollController;
  final bool startCollapsed;

  @override
  ConsumerState<ProjectFolderTree> createState() => _ProjectFolderTreeState();
}

class _ProjectFolderTreeState extends ConsumerState<ProjectFolderTree> {
  late Set<int> _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.startCollapsed
        ? <int>{}
        : widget.folders.map((f) => f.id).toSet();
  }

  @override
  void didUpdateWidget(ProjectFolderTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.startCollapsed && _expanded.isEmpty && widget.folders.isNotEmpty) {
      _expanded = widget.folders.map((f) => f.id).toSet();
    }
  }

  bool _hasChildren(int folderId) =>
      widget.folders.childrenOf(folderId).isNotEmpty;

  Future<void> _folderMenu(DocumentFolder folder) async {
    await showFolderActionsMenu(
      context,
      ref,
      widget.project,
      folder: folder,
      allFolders: widget.folders,
      documents: widget.documents,
    );
  }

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
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: widget.onNewFolder,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.symmetric(vertical: 6),
            children: [
              _folderTarget(
                folderId: null,
                child: _tile(
                  label: 'All items',
                  icon: Icons.layers_outlined,
                  selected: widget.selectedId == null,
                  depth: 0,
                  hasChildren: false,
                  expanded: true,
                  folder: null,
                  onTap: () => widget.onSelect(null),
                  onLongPress: null,
                  onToggle: null,
                ),
              ),
              ..._nodes(0),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _nodes(int parentId) {
    final out = <Widget>[];
    for (final f in widget.folders.childrenOf(parentId)) {
      final depth = folderTreeIndent(widget.folders, f.id);
      final kids = _hasChildren(f.id);
      final open = _expanded.contains(f.id);
      out.add(
        _folderTarget(
          folderId: f.id,
          child: _tile(
            label: f.name,
            icon: Icons.folder_outlined,
            selected: widget.selectedId == f.id,
            depth: depth,
            hasChildren: kids,
            expanded: open,
            folder: f,
            onTap: () => widget.onSelect(f.id),
            onLongPress: () => _folderMenu(f),
            onToggle: kids
                ? () => setState(() {
                      if (open) {
                        _expanded.remove(f.id);
                      } else {
                        _expanded.add(f.id);
                      }
                    })
                : null,
          ),
        ),
      );
      if (kids && open) {
        out.addAll(_nodes(f.id));
      }
    }
    return out;
  }

  Widget _folderTarget({required int? folderId, required Widget child}) {
    return DragTarget<Document>(
      onWillAcceptWithDetails: (d) {
        final target = folderId ?? 0;
        return d.data.folderId != target;
      },
      onAcceptWithDetails: (d) =>
          widget.onDocumentDropped(d.data, folderId),
      builder: (context, candidate, rejected) {
        final hover = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: hover
                ? AppColors.accent.withValues(alpha: 0.15)
                : Colors.transparent,
          ),
          child: child,
        );
      },
    );
  }

  Widget _tile({
    required String label,
    required IconData icon,
    required bool selected,
    required int depth,
    required bool hasChildren,
    required bool expanded,
    required DocumentFolder? folder,
    required VoidCallback onTap,
    required VoidCallback? onLongPress,
    required VoidCallback? onToggle,
  }) {
    return Material(
      color: selected
          ? AppColors.navy.withValues(alpha: 0.12)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8 + depth * 12.0, 4, 8, 4),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: hasChildren
                    ? IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                        onPressed: onToggle,
                        icon: Icon(
                          expanded
                              ? Icons.expand_more
                              : Icons.chevron_right,
                          color: AppColors.textSecondary,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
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
              if (folder != null)
                IconButton(
                  tooltip: 'Folder options',
                  icon: const Icon(Icons.more_vert, size: 16),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: () => _folderMenu(folder),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Left rail wrapper (desktop/tablet).
class ProjectFolderSidebar extends StatelessWidget {
  const ProjectFolderSidebar({
    super.key,
    required this.project,
    required this.folders,
    required this.documents,
    required this.selectedId,
    required this.onSelect,
    required this.onNewFolder,
    required this.onDocumentDropped,
  });

  final Project project;
  final List<DocumentFolder> folders;
  final List<Document> documents;
  final int? selectedId;
  final ValueChanged<int?> onSelect;
  final VoidCallback onNewFolder;
  final Future<void> Function(Document doc, int? folderId) onDocumentDropped;

  @override
  Widget build(BuildContext context) {
    return ProjectFolderTree(
      project: project,
      folders: folders,
      documents: documents,
      selectedId: selectedId,
      onSelect: onSelect,
      onNewFolder: onNewFolder,
      onDocumentDropped: onDocumentDropped,
      startCollapsed: false,
    );
  }
}

/// Compact folder picker for narrow layouts (legacy dropdown).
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

/// Draggable wrapper for document rows/cards (move to folder via drag).
class DraggableDocument extends StatelessWidget {
  const DraggableDocument({
    super.key,
    required this.doc,
    required this.child,
    this.enabled = true,
  });

  final Document doc;
  final Widget child;
  final bool enabled;

  static bool get _usePointerDrag =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  Widget _wrap(Widget feedback, Widget whenDragging) {
    if (_usePointerDrag) {
      return Draggable<Document>(
        data: doc,
        feedback: feedback,
        childWhenDragging: whenDragging,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        child: child,
      );
    }
    return LongPressDraggable<Document>(
      data: doc,
      feedback: feedback,
      childWhenDragging: whenDragging,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final feedback = Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(6),
      child: Opacity(
        opacity: 0.92,
        child: SizedBox(
          width: 160,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              doc.title.isEmpty ? '(untitled)' : doc.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ),
      ),
    );
    return _wrap(feedback, Opacity(opacity: 0.35, child: child));
  }
}
