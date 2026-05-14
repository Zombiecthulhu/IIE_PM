import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/document.dart';
import '../../models/project.dart';
import '../../state/active_tab_provider.dart';
import '../../state/cross_project_providers.dart';
import '../../state/navigate_to_project.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';
import '../project/widgets/file_thumbnail.dart';

/// Cross-project gallery. Shows photos by default; toggle to "All files" to
/// see every Document, regardless of category.
class FilesPhotosModulePage extends ConsumerStatefulWidget {
  const FilesPhotosModulePage({super.key});

  @override
  ConsumerState<FilesPhotosModulePage> createState() =>
      _FilesPhotosModulePageState();
}

class _FilesPhotosModulePageState
    extends ConsumerState<FilesPhotosModulePage> {
  bool _photosOnly = true;
  String? _projectFilter; // job # filter

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(allDocumentsProvider);
    final byId = ref.watch(projectByIdProvider).valueOrNull ?? const {};

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allDocumentsProvider),
      ),
      data: (docs) {
        final filtered = docs.where((d) {
          if (_photosOnly &&
              !(d.category.toLowerCase() == 'photos' ||
                  d.files.any((f) => f.isImage))) {
            return false;
          }
          if (_projectFilter != null) {
            final job = byId[d.projectId]?.projectNumber ?? '';
            if (job != _projectFilter) return false;
          }
          return true;
        }).toList();

        final projectNumbers = <String>{
          for (final d in docs)
            if ((byId[d.projectId]?.projectNumber ?? '').isNotEmpty)
              byId[d.projectId]!.projectNumber,
        }.toList()
          ..sort();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Toolbar(
                photosOnly: _photosOnly,
                onPhotosOnly: (v) =>
                    setState(() => _photosOnly = v),
                projectNumbers: projectNumbers,
                selectedProject: _projectFilter,
                onProject: (v) =>
                    setState(() => _projectFilter = v),
                shown: filtered.length,
                total: docs.length,
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.photo_library_outlined,
                  title: 'No files match the current filter',
                )
              else if (_photosOnly)
                _PhotoGrid(
                  docs: filtered,
                  byJob: (d) =>
                      byId[d.projectId]?.projectNumber ?? '',
                  projectFor: (d) => byId[d.projectId],
                  onOpenProject: (p) => navigateToProjectTab(
                    ref,
                    p,
                    tab: ProjectTab.filesPhotos,
                  ),
                )
              else
                _FilesList(
                  docs: filtered,
                  byJob: (d) =>
                      byId[d.projectId]?.projectNumber ?? '',
                  projectFor: (d) => byId[d.projectId],
                  onOpenProject: (p) => navigateToProjectTab(
                    ref,
                    p,
                    tab: ProjectTab.filesPhotos,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.photosOnly,
    required this.onPhotosOnly,
    required this.projectNumbers,
    required this.selectedProject,
    required this.onProject,
    required this.shown,
    required this.total,
  });

  final bool photosOnly;
  final ValueChanged<bool> onPhotosOnly;
  final List<String> projectNumbers;
  final String? selectedProject;
  final ValueChanged<String?> onProject;
  final int shown;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.photo_library_outlined,
                    size: 16, color: AppColors.navy),
                const SizedBox(width: 8),
                const Text('Files & Photos',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    )),
                const Spacer(),
                Text(
                  shown == total ? '$total files' : '$shown of $total',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Photos only', style: TextStyle(fontSize: 11)),
                  selected: photosOnly,
                  onSelected: onPhotosOnly,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('All files', style: TextStyle(fontSize: 11)),
                  selected: !photosOnly,
                  onSelected: (v) => onPhotosOnly(!v),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (projectNumbers.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 28,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _Pill(
                      label: 'All projects',
                      active: selectedProject == null,
                      onTap: () => onProject(null),
                    ),
                    for (final p in projectNumbers) ...[
                      const SizedBox(width: 6),
                      _Pill(
                        label: p,
                        active: p == selectedProject,
                        onTap: () =>
                            onProject(p == selectedProject ? null : p),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.navy : Colors.white,
          border: Border.all(
              color: active ? AppColors.navy : AppColors.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.docs,
    required this.byJob,
    required this.projectFor,
    required this.onOpenProject,
  });
  final List<Document> docs;
  final String Function(Document) byJob;
  final Project? Function(Document) projectFor;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(builder: (context, c) {
          final tile = c.maxWidth >= 1100
              ? 144.0
              : (c.maxWidth >= 720 ? 120.0 : 96.0);
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in docs)
                for (final f in d.files)
                  if (f.isImage)
                    _PhotoTile(
                      doc: d,
                      file: f,
                      size: tile,
                      jobNumber: byJob(d),
                      project: projectFor(d),
                      onOpenProject: onOpenProject,
                    ),
            ],
          );
        }),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.doc,
    required this.file,
    required this.size,
    required this.jobNumber,
    required this.project,
    required this.onOpenProject,
  });

  final Document doc;
  final FileEntry file;
  final double size;
  final String jobNumber;
  final Project? project;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    final tooltip = jobNumber.isEmpty
        ? (doc.title.isEmpty ? file.name : doc.title)
        : '$jobNumber · ${doc.title.isEmpty ? file.name : doc.title}';
    return Tooltip(
      message: tooltip,
      child: Stack(
        children: [
          FileThumbnail(
            file: file,
            size: size,
            onTap: () => FullscreenImageViewer.show(context, file),
          ),
          if (project != null)
            Positioned(
              right: 4,
              bottom: 4,
              child: Material(
                color: Colors.black.withValues(alpha: 0.55),
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onOpenProject(project!),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (jobNumber.isNotEmpty) ...[
                          Text(
                            jobNumber,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(width: 3),
                        ],
                        const Icon(Icons.open_in_new,
                            size: 11, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilesList extends StatelessWidget {
  const _FilesList({
    required this.docs,
    required this.byJob,
    required this.projectFor,
    required this.onOpenProject,
  });
  final List<Document> docs;
  final String Function(Document) byJob;
  final Project? Function(Document) projectFor;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < docs.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _DocRow(
              doc: docs[i],
              jobNumber: byJob(docs[i]),
              project: projectFor(docs[i]),
              onOpenProject: onOpenProject,
            ),
          ],
        ],
      ),
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({
    required this.doc,
    required this.jobNumber,
    required this.project,
    required this.onOpenProject,
  });
  final Document doc;
  final String jobNumber;
  final Project? project;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    final f = doc.firstFile;
    return InkWell(
      onTap: f == null
          ? (project == null ? null : () => onOpenProject(project!))
          : () {
              if (f.isImage) {
                FullscreenImageViewer.show(context, f);
              } else if (project != null) {
                onOpenProject(project!);
              }
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            f != null
                ? FileThumbnail(file: f, size: 28, borderRadius: 4)
                : const Icon(Icons.insert_drive_file_outlined,
                    size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 10),
            if (jobNumber.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(jobNumber,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    )),
              ),
            Expanded(
              child: Text(
                doc.title.isEmpty
                    ? (f?.name ?? '(untitled)')
                    : doc.title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
            if (doc.category.isNotEmpty)
              TagChip(text: doc.category, color: AppColors.accent),
            const SizedBox(width: 8),
            Text(
              doc.uploadDate.split('T').first,
              style: const TextStyle(fontSize: 11),
            ),
            if (project != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: IconButton(
                  tooltip: 'Open project · Files & Photos',
                  icon: const Icon(Icons.open_in_new,
                      size: 14, color: AppColors.navy),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 24, minHeight: 24),
                  onPressed: () => onOpenProject(project!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
