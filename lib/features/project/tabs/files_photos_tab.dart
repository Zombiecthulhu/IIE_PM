import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/document_folder_ops.dart';
import '../widgets/document_folder_sheet.dart';
import '../widgets/document_upload_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/file_thumbnail.dart';
import '../widgets/folder_tree_nav.dart';
import '../widgets/project_files_fab.dart';
import '../widgets/project_files_workspace.dart';
import '../widgets/project_folder_panel.dart';

class FilesPhotosTab extends ConsumerStatefulWidget {
  const FilesPhotosTab({super.key, required this.project});
  final Project project;

  @override
  ConsumerState<FilesPhotosTab> createState() => _FilesPhotosTabState();
}

class _FilesPhotosTabState extends ConsumerState<FilesPhotosTab> {
  int? _folderScopeId;

  Future<void> _upload({UploadDialogMode mode = UploadDialogMode.photos}) async {
    final ok = await DocumentUploadDialog.show(
      context,
      widget.project,
      mode: mode,
      initialFolderId: _folderScopeId,
    );
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Uploaded to ${widget.project.projectNumber}'),
          backgroundColor: AppColors.statusActive,
        ),
      );
    }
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

  bool _isPhoto(Document d) {
    if (d.category.toLowerCase() == 'photos') return true;
    return d.files.any((f) => f.isImage);
  }

  static int _imageCount(Iterable<Document> docs) => docs.fold<int>(
        0,
        (s, d) => s + d.files.where((f) => f.isImage).length,
      );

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
          final photoDocsAll = docs.where(_isPhoto).toList();
          final photoDocsFiltered =
              photoDocsAll.forFolderScope(_folderScopeId);

          final fromProject = widget.project.photos;
          final hasAny = photoDocsAll.isNotEmpty || fromProject.isNotEmpty;

          if (!hasAny) {
            return EmptyState(
              icon: Icons.photo_camera_outlined,
              title: 'No photos for this project yet',
              subtitle:
                  'Create folders, then upload photos or drag them onto the page.',
              action: Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => _upload(),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                    label: const Text('Upload photos'),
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
                  photosOnly: true,
                ),
                header: _PhotosScopeHeader(
                  folders: folders,
                  documents: docs,
                  project: widget.project,
                  scopeId: _folderScopeId,
                  onScope: (id) => setState(() => _folderScopeId = id),
                  onNewFolder: () => _newFolder(folders),
                  onUpload: _upload,
                  wide: wide,
                ),
                body: _body(
                  context,
                  photoDocsFiltered,
                  fromProject,
                  folders,
                  docs,
                  wide,
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: ProjectFilesFab(
                  heroTag: 'photos-${widget.project.id}',
                  project: widget.project,
                  onUploadFiles: () =>
                      _upload(mode: UploadDialogMode.files),
                  onUploadPhotos: () => _upload(),
                  onNewFolder: () => _newFolder(folders),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _body(
    BuildContext context,
    List<Document> photoDocsFiltered,
    List<FileEntry> fromProject,
    List<DocumentFolder> folders,
    List<Document> allDocs,
    bool wide,
  ) {
    if (photoDocsFiltered.isEmpty && fromProject.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.filter_alt_off_outlined,
                  size: 40, color: AppColors.textSecondary),
              const SizedBox(height: 8),
              const Text('No photos in this folder',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _upload(),
                icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                label: const Text('Upload photos'),
              ),
            ],
          ),
        ),
      );
    }

    final pad = AppBreakpoints.pageHorizontalPadding(
      MediaQuery.sizeOf(context).width,
    );
    final sections = <Widget>[];

    if (fromProject.isNotEmpty) {
      sections.add(
        _Section(
          label: 'Project Photos field',
          subtitle: _folderScopeId == null
              ? null
              : 'Images on the project row (not in document folders).',
          count: fromProject.length,
          child: _PhotoGrid(
            files: fromProject,
            onTap: (f) => FullscreenImageViewer.show(context, f),
          ),
        ),
      );
      sections.add(const SizedBox(height: 16));
    }

    if (photoDocsFiltered.isNotEmpty) {
      if (_folderScopeId != null) {
        sections.add(
          _Section(
            label: 'In this folder',
            count: _imageCount(photoDocsFiltered),
            child: _DocPhotoGrid(
              docs: photoDocsFiltered,
              project: widget.project,
              folders: folders,
            ),
          ),
        );
      } else {
        final byFolder = <String, List<Document>>{};
        for (final d in photoDocsFiltered) {
          final key = d.folderId == 0
              ? '— No folder —'
              : folders.pathLabelsFor(d.folderId).join(' / ');
          byFolder.putIfAbsent(key, () => []).add(d);
        }
        final keys = byFolder.keys.toList()
          ..sort((a, b) {
            if (a == '— No folder —') return 1;
            if (b == '— No folder —') return -1;
            return a.toLowerCase().compareTo(b.toLowerCase());
          });
        for (final key in keys) {
          sections.add(
            _Section(
              label: key,
              count: _imageCount(byFolder[key]!),
              child: _DocPhotoGrid(
                docs: byFolder[key]!,
                project: widget.project,
                folders: folders,
              ),
            ),
          );
          sections.add(const SizedBox(height: 16));
        }
      }
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 16, pad, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: sections,
      ),
    );
  }
}

class _PhotosScopeHeader extends ConsumerWidget {
  const _PhotosScopeHeader({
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
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Photos',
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
            ),
            OutlinedButton.icon(
              onPressed: () => onUpload(),
              icon: const Icon(Icons.cloud_upload_outlined, size: 16),
              label: const Text('Upload'),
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
        const Text(
          'Drag a photo onto a folder to move it. ⋮ on a file: rename, move, or delete.',
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.label,
    this.subtitle,
    required this.count,
    required this.child,
  });

  final String label;
  final String? subtitle;
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.photo_library_outlined,
                    size: 16, color: AppColors.navy),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      if (subtitle != null)
                        Text(subtitle!,
                            style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                Text('$count',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({required this.files, required this.onTap});
  final List<FileEntry> files;
  final void Function(FileEntry) onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final tile = _tileSize(c.maxWidth);
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in files)
            FileThumbnail(file: f, size: tile, onTap: () => onTap(f)),
        ],
      );
    });
  }

  static double _tileSize(double w) {
    if (AppBreakpoints.isPhone(w)) return 88;
    if (w >= 1100) return 144;
    if (w >= 720) return 120;
    return 96;
  }
}

class _DocPhotoGrid extends ConsumerWidget {
  const _DocPhotoGrid({
    required this.docs,
    required this.project,
    required this.folders,
  });

  final List<Document> docs;
  final Project project;
  final List<DocumentFolder> folders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(builder: (context, c) {
      final tile = _PhotoGrid._tileSize(c.maxWidth);
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final d in docs)
            for (final f in d.files)
              if (f.isImage)
                DraggableDocument(
                  doc: d,
                  child: Stack(
                    children: [
                      FileThumbnail(
                        file: f,
                        size: tile,
                        onTap: () => FullscreenImageViewer.show(context, f),
                      ),
                      Positioned(
                        right: 2,
                        top: 2,
                        child: Material(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(12),
                          child: PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.more_vert,
                                size: 16, color: Colors.white),
                            onSelected: (v) async {
                              switch (v) {
                                case 'rename':
                                  await showRenameDocumentSheet(
                                    context,
                                    ref,
                                    project,
                                    doc: d,
                                  );
                                case 'move':
                                  await showMoveDocumentSheet(
                                    context,
                                    ref,
                                    project,
                                    doc: d,
                                    allFolders: folders,
                                  );
                                case 'delete':
                                  await showDeleteDocumentConfirm(
                                    context,
                                    ref,
                                    project,
                                    doc: d,
                                  );
                              }
                            },
                            itemBuilder: (_) => documentActionMenuItems(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ],
      );
    });
  }
}
