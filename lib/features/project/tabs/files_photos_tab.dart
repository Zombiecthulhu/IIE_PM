import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/document_folder_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/file_thumbnail.dart';
import '../widgets/folder_tree_nav.dart';
import '../widgets/photo_upload_dialog.dart';

/// Documents (780) for the project filtered to image-bearing rows
/// (Category=Photos OR any file with image MIME). Plus the project's own
/// `Photos` field. Uses the same folder tree as Documents.
class FilesPhotosTab extends ConsumerStatefulWidget {
  const FilesPhotosTab({super.key, required this.project});
  final Project project;

  @override
  ConsumerState<FilesPhotosTab> createState() => _FilesPhotosTabState();
}

class _FilesPhotosTabState extends ConsumerState<FilesPhotosTab> {
  /// null = all folders; otherwise this folder and descendants.
  int? _folderScopeId;

  Future<void> _upload(BuildContext context) async {
    final ok = await PhotoUploadDialog.show(context, widget.project);
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Photos uploaded for ${widget.project.projectNumber}'),
          backgroundColor: AppColors.statusActive,
        ),
      );
    }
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

    return Stack(
      children: [
        docsAsync.when(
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
              final photoDocsFiltered = _folderScopeId == null
                  ? photoDocsAll
                  : photoDocsAll
                      .where((d) =>
                          d.folderId != 0 &&
                          folders
                              .subtreeFolderIds(_folderScopeId!)
                              .contains(d.folderId))
                      .toList();

              final fromProject = widget.project.photos;
              final hasDocPhotos = photoDocsAll.isNotEmpty;
              final hasAny = hasDocPhotos || fromProject.isNotEmpty;

              if (!hasAny) {
                return EmptyState(
                  icon: Icons.photo_camera_outlined,
                  title: 'No photos for this project yet',
                  subtitle:
                      'Add folders (areas, dates, zones…) then upload. You can pick a folder in the upload dialog.',
                  action: FilledButton.icon(
                    onPressed: () => _upload(context),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                    label: const Text('Upload photos'),
                  ),
                );
              }

              Widget headerFor(bool wide) => _PhotosScopeHeader(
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

              Widget bodyFor(bool wide) {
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
                          const Text(
                            'No photos in this folder',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Try “All items”, another folder, or upload.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final sections = <Widget>[];

                if (fromProject.isNotEmpty) {
                  sections.add(
                    _Section(
                      label: 'Project Photos field',
                      subtitle: _folderScopeId == null
                          ? null
                          : 'Images attached on the project row (not in document folders).',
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
                      final list = byFolder[key]!;
                      sections.add(
                        _Section(
                          label: key,
                          count: _imageCount(list),
                          child: _DocPhotoGrid(
                            docs: list,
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
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: sections,
                  ),
                );
              }

              return LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth >= 960;
                  final header = headerFor(wide);
                  final body = bodyFor(wide);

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
                              onSelect: (id) =>
                                  setState(() => _folderScopeId = id),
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
                                padding:
                                    const EdgeInsets.fromLTRB(16, 16, 16, 0),
                                child: header,
                              ),
                              Expanded(child: body),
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
                      Expanded(child: body),
                    ],
                  );
                },
              );
            },
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'photos-${widget.project.id}',
            onPressed: () => _upload(context),
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('Upload photos'),
          ),
        ),
      ],
    );
  }
}

class _PhotosScopeHeader extends StatelessWidget {
  const _PhotosScopeHeader({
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
              'Photos',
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
              ? 'Use folders to group by location, date, or revision. Long-press a thumbnail to move its document.'
              : 'Showing photos in this folder and subfolders.',
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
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
                      Text(
                        label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textSecondary,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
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
                Tooltip(
                  message:
                      '${d.title.isEmpty ? f.name : d.title}\nLong-press: move to folder…',
                  child: GestureDetector(
                    onLongPress: () async {
                      await showMoveDocumentSheet(
                        context,
                        ref,
                        project,
                        doc: d,
                        allFolders: folders,
                      );
                    },
                    child: FileThumbnail(
                      file: f,
                      size: tile,
                      onTap: () => FullscreenImageViewer.show(context, f),
                    ),
                  ),
                ),
        ],
      );
    });
  }
}
