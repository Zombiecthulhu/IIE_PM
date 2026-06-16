import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/data_card.dart';
import '../widgets/document_folder_ops.dart';
import '../widgets/document_folder_sheet.dart';
import '../widgets/document_upload_dialog.dart';
import '../widgets/folder_tree_nav.dart';
import '../widgets/empty_state.dart';
import '../widgets/file_thumbnail.dart';
import '../widgets/project_files_fab.dart';
import '../widgets/project_files_workspace.dart';
import '../widgets/project_folder_panel.dart';

class DocumentsTab extends ConsumerStatefulWidget {
  const DocumentsTab({super.key, required this.project});
  final Project project;

  @override
  ConsumerState<DocumentsTab> createState() => _DocumentsTabState();
}

class _DocumentsTabState extends ConsumerState<DocumentsTab> {
  String? _categoryFilter;
  int? _folderScopeId;

  Future<void> _upload({UploadDialogMode mode = UploadDialogMode.files}) async {
    await DocumentUploadDialog.show(
      context,
      widget.project,
      mode: mode,
      initialFolderId: _folderScopeId,
    );
  }

  void _newFolder(List<DocumentFolder> folders) {
    showNewFolderSheet(
      context,
      ref,
      widget.project,
      parentFolderId: _folderScopeId,
      allFolders: folders,
    );
  }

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
          if (docs.isEmpty && folders.isEmpty) {
            return EmptyState(
              icon: Icons.folder_open_outlined,
              title: 'No documents yet',
              subtitle:
                  'Create folders, then upload drawings, submittals, and photos.',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => _upload(),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                    label: const Text('Upload files'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _newFolder(folders),
                    icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                    label: const Text('New folder'),
                  ),
                ],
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

          final filtered = filteredByCat.forFolderScope(_folderScopeId);

          final wide =
              AppBreakpoints.useFolderPanelRail(MediaQuery.sizeOf(context).width);

          return Stack(
            children: [
              ProjectFilesWorkspace(
                project: widget.project,
                folders: folders,
                documents: docs,
                scopeId: _folderScopeId,
                onScope: (id) => setState(() => _folderScopeId = id),
                onNewFolder: () => _newFolder(folders),
                onFilesDropped: (files) => handleDroppedFiles(
                  context,
                  widget.project,
                  files: files,
                  folderId: _folderScopeId,
                ),
                header: _ScopeHeader(
                  folders: folders,
                  documents: docs,
                  project: widget.project,
                  scopeId: _folderScopeId,
                  onScope: (id) => setState(() => _folderScopeId = id),
                  onNewFolder: () => _newFolder(folders),
                  onUpload: _upload,
                  wide: wide,
                ),
                body: _buildDocumentList(
                  context,
                  filtered,
                  folders,
                  categories,
                  docs.length,
                  wide,
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: ProjectFilesFab(
                  heroTag: 'docs-${widget.project.id}',
                  project: widget.project,
                  onUploadFiles: () => _upload(),
                  onUploadPhotos: () =>
                      _upload(mode: UploadDialogMode.photos),
                  onNewFolder: () => _newFolder(folders),
                ),
              ),
            ],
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
    bool wide,
  ) {
    final pad = AppBreakpoints.pageHorizontalPadding(
      MediaQuery.sizeOf(context).width,
    );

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
              const Text(
                'Nothing in this view',
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _upload(),
                icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                label: const Text('Upload files'),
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
      padding: EdgeInsets.fromLTRB(pad, 16, pad, 96),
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
                  if (wide)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: _ListHeader(),
                    ),
                  if (wide) const Divider(height: 1),
                  for (var i = 0; i < byFolder[key]!.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _DocRow(
                      doc: byFolder[key]![i],
                      project: widget.project,
                      folders: folders,
                      compact: !wide,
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

class _ScopeHeader extends ConsumerWidget {
  const _ScopeHeader({
    required this.folders,
    required this.documents,
    required this.project,
    required this.scopeId,
    required this.onScope,
    required this.onNewFolder,
    required this.onUpload,
    required this.wide,
  });

  final List<DocumentFolder> folders;
  final List<Document> documents;
  final Project project;
  final int? scopeId;
  final ValueChanged<int?> onScope;
  final VoidCallback onNewFolder;
  final Future<void> Function({UploadDialogMode mode}) onUpload;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            if (!wide)
              ProjectFolderPanel(
                project: project,
                folders: folders,
                documents: documents,
                selectedId: scopeId,
                onSelect: onScope,
                onNewFolder: onNewFolder,
                onDocumentDropped: (doc, fid) => moveDocumentToFolder(
                  context,
                  ref,
                  project: project,
                  doc: doc,
                  folderId: fid,
                ),
              ),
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
            OutlinedButton.icon(
              onPressed: () => onUpload(),
              icon: const Icon(Icons.cloud_upload_outlined, size: 16),
              label: const Text('Upload'),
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
        FolderScopeToolbar(
          project: project,
          folders: folders,
          documents: documents,
          scopeId: scopeId,
        ),
        const SizedBox(height: 4),
        Text(
          scopeId == null
              ? 'Drag a row onto a folder to move it. ⋮ on a file: rename, move, or delete.'
              : 'Files directly in this folder only — open a subfolder to see its files.',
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _pill('All  ·  $total', selected == null, () => onChange(null)),
          const SizedBox(width: 6),
          for (final c in categories) ...[
            _pill(c, c == selected, () => onChange(c)),
            const SizedBox(width: 6),
          ],
        ],
      ),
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
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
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
    this.compact = false,
  });

  final Document doc;
  final Project project;
  final List<DocumentFolder> folders;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = doc.firstFile;
    final row = InkWell(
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
        child: compact
            ? Row(
                children: [
                  if (file != null)
                    FileThumbnail(file: file, size: 36, borderRadius: 4)
                  else
                    const Icon(Icons.insert_drive_file_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: _titleBlock(file)),
                  _menu(context, ref),
                ],
              )
            : Row(
                children: [
                  if (file != null)
                    FileThumbnail(file: file, size: 28, borderRadius: 4)
                  else
                    const Icon(Icons.insert_drive_file_outlined,
                        size: 18, color: AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(flex: 5, child: _titleBlock(file)),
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
                  _menu(context, ref),
                ],
              ),
      ),
    );

    return DraggableDocument(doc: doc, child: row);
  }

  Widget _titleBlock(FileEntry? file) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          doc.title.isEmpty ? '(untitled)' : doc.title,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
        ),
        if (doc.folderId != 0)
          Text(
            folders.pathLabelsFor(doc.folderId).join(' / '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: 10.5, color: AppColors.textSecondary),
          ),
        if (compact && doc.category.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TagChip(text: doc.category, color: AppColors.accent),
          ),
      ],
    );
  }

  Widget _menu(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, size: 18),
      padding: EdgeInsets.zero,
      onSelected: (v) async {
        switch (v) {
          case 'rename':
            await showRenameDocumentSheet(context, ref, project, doc: doc);
          case 'move':
            await showMoveDocumentSheet(
              context,
              ref,
              project,
              doc: doc,
              allFolders: folders,
            );
          case 'delete':
            await showDeleteDocumentConfirm(context, ref, project, doc: doc);
        }
      },
      itemBuilder: (context) => documentActionMenuItems(),
    );
  }
}
