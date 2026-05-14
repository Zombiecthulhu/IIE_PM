import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/data_card.dart';
import '../widgets/document_folder_sheet.dart';
import '../widgets/folder_tree_nav.dart';
import '../widgets/empty_state.dart';
import '../widgets/file_thumbnail.dart';

class DocumentsTab extends ConsumerStatefulWidget {
  const DocumentsTab({super.key, required this.project});
  final Project project;

  @override
  ConsumerState<DocumentsTab> createState() => _DocumentsTabState();
}

class _DocumentsTabState extends ConsumerState<DocumentsTab> {
  String? _categoryFilter;
  /// null = all folders; otherwise filter to this folder and descendants.
  int? _folderScopeId;

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(documentsByProjectProvider(widget.project.id));
    final foldersAsync = ref.watch(foldersByProjectProvider(widget.project.id));

    return docsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () =>
            ref.invalidate(documentsByProjectProvider(widget.project.id)),
      ),
      data: (docs) => foldersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorCard(
          error: e,
          onRetry: () =>
              ref.invalidate(foldersByProjectProvider(widget.project.id)),
        ),
        data: (folders) {
          if (docs.isEmpty) {
            return EmptyState(
              icon: Icons.folder_open_outlined,
              title: 'No documents yet',
              subtitle:
                  'Add folders (Drawings, Revisions, areas…) then upload files from Baserow or organize here.',
              action: OutlinedButton.icon(
                onPressed: () => showNewFolderSheet(
                  context,
                  ref,
                  widget.project,
                  parentFolderId: _folderScopeId,
                  allFolders: folders,
                ),
                icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                label: const Text('New folder'),
              ),
            );
          }

          final categories = <String>{
                for (final d in docs)
                  if (d.category.isNotEmpty) d.category,
              }.toList()
                ..sort();

          final filteredByCat = _categoryFilter == null
              ? docs
              : docs.where((d) => d.category == _categoryFilter).toList();

          final filtered = _folderScopeId == null
              ? filteredByCat
              : filteredByCat
                  .where((d) =>
                      d.folderId != 0 &&
                      folders.subtreeFolderIds(_folderScopeId!).contains(d.folderId))
                  .toList();

          return LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth >= 960;
              final header = _ScopeHeader(
                folders: folders,
                scopeId: _folderScopeId,
                onScope: (id) => setState(() => _folderScopeId = id),
                onNewFolder: () => showNewFolderSheet(
                  context,
                  ref,
                  widget.project,
                  parentFolderId: _folderScopeId,
                  allFolders: folders,
                ),
                wide: wide,
              );

              final list = _buildDocumentList(
                context,
                filtered,
                folders,
                categories,
                docs.length,
              );

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 252,
                      child: Card(
                        margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                        child: ProjectFolderSidebar(
                          folders: folders,
                          selectedId: _folderScopeId,
                          onSelect: (id) => setState(() => _folderScopeId = id),
                          onNewFolder: () => showNewFolderSheet(
                            context,
                            ref,
                            widget.project,
                            parentFolderId: _folderScopeId,
                            allFolders: folders,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                            child: header,
                          ),
                          Expanded(child: list),
                        ],
                      ),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: header,
                  ),
                  list,
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildDocumentList(
    BuildContext context,
    List<Document> filtered,
    List<DocumentFolder> folders,
    List<String> categories,
    int projectDocCount,
  ) {
    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.filter_alt_off_outlined,
                  size: 40, color: AppColors.textSecondary),
              const SizedBox(height: 8),
              Text(
                _folderScopeId == null && _categoryFilter == null
                    ? 'No documents match'
                    : 'Nothing in this view',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Try another folder, category, or clear filters.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    late final Map<String, List<Document>> byFolder;
    if (_folderScopeId != null) {
      byFolder = {'In this folder': filtered};
    } else {
      byFolder = {};
      for (final d in filtered) {
        final key = d.folderId == 0
            ? '— No folder —'
            : folders.pathLabelsFor(d.folderId).join(' / ');
        byFolder.putIfAbsent(key, () => []).add(d);
      }
    }

    final keys = byFolder.keys.toList()
      ..sort((a, b) {
        if (a == '— No folder —') return 1;
        if (b == '— No folder —') return -1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CategoryFilterBar(
            categories: categories,
            selected: _categoryFilter,
            total: projectDocCount,
            onChange: (c) => setState(() => _categoryFilter = c),
          ),
          const SizedBox(height: 12),
          for (final key in keys) ...[
            DataCard(
              title: key,
              icon: Icons.folder_outlined,
              trailing: Text('${byFolder[key]!.length}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  )),
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: _ListHeader(),
                  ),
                  const Divider(height: 1),
                  for (var i = 0; i < byFolder[key]!.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _DocRow(
                      doc: byFolder[key]![i],
                      project: widget.project,
                      folders: folders,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _ScopeHeader extends StatelessWidget {
  const _ScopeHeader({
    required this.folders,
    required this.scopeId,
    required this.onScope,
    required this.onNewFolder,
    required this.wide,
  });

  final List<DocumentFolder> folders;
  final int? scopeId;
  final ValueChanged<int?> onScope;
  final VoidCallback onNewFolder;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            const Text(
              'Documents & files',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: AppColors.textPrimary,
              ),
            ),
            if (!wide) ...[
              SizedBox(
                width: 280,
                child: ProjectFolderScopeDropdown(
                  folders: folders,
                  value: scopeId,
                  onChanged: onScope,
                ),
              ),
            ],
            OutlinedButton.icon(
              onPressed: onNewFolder,
              icon: const Icon(Icons.create_new_folder_outlined, size: 16),
              label: const Text('New folder'),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FolderScopeBreadcrumb(
          folders: folders,
          scopeId: scopeId,
          onScope: onScope,
        ),
        const SizedBox(height: 4),
        Text(
          scopeId == null
              ? 'Browse everything, or pick a folder in the sidebar to focus.'
              : 'Showing files in this folder and subfolders.',
          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({
    required this.categories,
    required this.selected,
    required this.total,
    required this.onChange,
  });

  final List<String> categories;
  final String? selected;
  final int total;
  final ValueChanged<String?> onChange;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _pill('All  ·  $total', selected == null, () => onChange(null)),
        const SizedBox(width: 6),
        for (final c in categories) ...[
          _pill(c, c == selected, () => onChange(c)),
          const SizedBox(width: 6),
        ],
      ],
    );
  }

  Widget _pill(String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.navy : Colors.white,
          border: Border.all(
            color: active ? AppColors.navy : AppColors.border,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ListHeader extends StatelessWidget {
  const _ListHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 10.5,
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: const [
          SizedBox(width: 44),
          Expanded(flex: 5, child: Text('TITLE', style: style)),
          Expanded(flex: 2, child: Text('CATEGORY', style: style)),
          Expanded(flex: 2, child: Text('UPLOADED BY', style: style)),
          Expanded(flex: 2, child: Text('DATE', style: style)),
          SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _DocRow extends ConsumerWidget {
  const _DocRow({
    required this.doc,
    required this.project,
    required this.folders,
  });

  final Document doc;
  final Project project;
  final List<DocumentFolder> folders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = doc.firstFile;
    return InkWell(
      onTap: file == null
          ? null
          : () async {
              if (file.isImage) {
                await FullscreenImageViewer.show(context, file);
              } else {
                final uri = Uri.tryParse(file.resolvedUrl);
                if (uri != null) await launchUrl(uri);
              }
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            if (file != null)
              FileThumbnail(file: file, size: 28, borderRadius: 4)
            else
              const Icon(Icons.insert_drive_file_outlined,
                  size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doc.title.isEmpty ? '(untitled)' : doc.title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                  if (doc.folderId != 0)
                    Text(
                      folders.pathLabelsFor(doc.folderId).join(' / '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10.5, color: AppColors.textSecondary),
                    ),
                  if (doc.description.isNotEmpty)
                    Text(
                      doc.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary),
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: doc.category.isEmpty
                  ? const SizedBox.shrink()
                  : TagChip(text: doc.category, color: AppColors.accent),
            ),
            Expanded(
              flex: 2,
              child: Text(
                doc.uploadedBy.isEmpty ? '—' : doc.uploadedBy,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                doc.uploadDate.split('T').first,
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, size: 18),
              padding: EdgeInsets.zero,
              onSelected: (v) async {
                if (v == 'move') {
                  await showMoveDocumentSheet(
                    context,
                    ref,
                    project,
                    doc: doc,
                    allFolders: folders,
                  );
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'move',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.drive_file_move_outline, size: 18),
                    title: Text('Move to folder…', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
