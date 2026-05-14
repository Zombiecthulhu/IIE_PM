import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/documents_repository.dart';
import '../../../data/file_uploader.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import 'document_folder_sheet.dart';
import 'folder_tree_nav.dart';
import 'photo_picker_field.dart';

/// Modal that lets the user pick photos and attach them to a project as a new
/// Document row in the `Photos` category. On success it invalidates the
/// project's documents provider so the Files & Photos tab refreshes.
class PhotoUploadDialog extends ConsumerStatefulWidget {
  const PhotoUploadDialog({super.key, required this.project});
  final Project project;

  static Future<bool?> show(BuildContext context, Project project) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PhotoUploadDialog(project: project),
    );
  }

  @override
  ConsumerState<PhotoUploadDialog> createState() => _PhotoUploadDialogState();
}

class _PhotoUploadDialogState extends ConsumerState<PhotoUploadDialog> {
  final List<PickedPhoto> _photos = <PickedPhoto>[];
  final _title = TextEditingController();
  final _description = TextEditingController();

  bool _submitting = false;
  String _submittingLabel = 'Uploading…';
  Object? _submitError;
  int? _folderId;

  @visibleForTesting
  void debugAddPhotos(List<PickedPhoto> photos) {
    setState(() => _photos.addAll(photos));
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_photos.isEmpty) {
      setState(() => _submitError = 'Pick at least one photo to upload.');
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
      _submittingLabel =
          'Uploading ${_photos.length} photo${_photos.length == 1 ? '' : 's'}…';
    });

    try {
      final uploaded = await ref.read(fileUploaderProvider).uploadAll(_photos);

      if (!mounted) return;
      setState(() => _submittingLabel = 'Saving document…');

      final title = _title.text.trim().isEmpty
          ? _defaultTitle()
          : _title.text.trim();
      final input = DocumentInput(
        title: title,
        projectId: widget.project.id,
        files: uploaded,
        category: 'Photos',
        description: _description.text.trim(),
        folderId: _folderId,
      );

      await ref.read(documentsRepositoryProvider).create(input);
      if (!mounted) return;
      ref.invalidate(documentsByProjectProvider(widget.project.id));
      ref.invalidate(foldersByProjectProvider(widget.project.id));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitError = e;
        _submitting = false;
      });
    }
  }

  String _defaultTitle() {
    final now = DateTime.now();
    final d = '${now.year}-${_pad(now.month)}-${_pad(now.day)}';
    final n = _photos.length;
    return 'Photos · $d · $n photo${n == 1 ? '' : 's'}';
  }

  String _pad(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final foldersAsync = ref.watch(foldersByProjectProvider(widget.project.id));

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(project: widget.project),
            const Divider(height: 1),
            Flexible(
              child: foldersAsync.when(
                loading: () => const Center(child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                )),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Could not load folders: $e',
                      style: TextStyle(color: Colors.red.shade800, fontSize: 12)),
                ),
                data: (folders) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label('Title (optional)'),
                      TextField(
                        controller: _title,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: _defaultTitle(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _label('Description (optional)'),
                      TextField(
                        controller: _description,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'Where, what, anything worth noting…',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _label('Folder (optional)'),
                      ProjectFolderScopeDropdown(
                        folders: folders,
                        value: _folderId,
                        onChanged: (v) => setState(() => _folderId = v),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _submitting
                              ? null
                              : () async {
                                  await showNewFolderSheet(
                                    context,
                                    ref,
                                    widget.project,
                                    parentFolderId: _folderId,
                                    allFolders: folders,
                                  );
                                  if (context.mounted) setState(() {});
                                },
                          icon: const Icon(Icons.create_new_folder_outlined, size: 16),
                          label: const Text('New folder'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      PhotoPickerField(
                        photos: _photos,
                        enabled: !_submitting,
                        onAdd: (p) => setState(() => _photos.addAll(p)),
                        onRemoveAt: (i) =>
                            setState(() => _photos.removeAt(i)),
                        hint:
                            'Photos upload to Baserow user-files and a Documents row is created (Category=Photos).',
                      ),
                      if (_submitError != null) ...[
                        const SizedBox(height: 12),
                        _ErrorBanner(error: _submitError!),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Spacer(),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.cloud_upload_outlined, size: 16),
                    label: Text(_submitting
                        ? _submittingLabel
                        : 'Upload ${_photos.length} photo${_photos.length == 1 ? '' : 's'}'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
            letterSpacing: 0.3,
          ),
        ),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.project});
  final Project project;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      child: Row(
        children: [
          const Icon(Icons.add_photo_alternate_outlined,
              size: 18, color: AppColors.navy),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Upload photos',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${project.projectNumber}  ·  ${project.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        border: Border.all(color: Colors.red.shade200),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Upload failed: $error',
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.red.shade900,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
