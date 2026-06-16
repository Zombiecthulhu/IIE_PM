import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/documents_repository.dart';
import '../../../data/file_uploader.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import 'document_folder_sheet.dart';
import 'folder_drop_zone.dart';
import 'folder_tree_nav.dart';
import 'photo_picker_field.dart';

/// Document categories for table 780.
const kDocumentCategories = [
  'Photos',
  'Drawings',
  'Submittals',
  'Specifications',
  'RFIs',
  'Correspondence',
  'Other',
];

enum UploadDialogMode { files, photos }

/// Upload files or photos into Documents (780) with optional folder.
class DocumentUploadDialog extends ConsumerStatefulWidget {
  const DocumentUploadDialog({
    super.key,
    required this.project,
    this.mode = UploadDialogMode.files,
    this.initialFolderId,
    this.initialFiles = const [],
  });

  final Project project;
  final UploadDialogMode mode;
  final int? initialFolderId;
  final List<PickedPhoto> initialFiles;

  static Future<bool?> show(
    BuildContext context,
    Project project, {
    UploadDialogMode mode = UploadDialogMode.files,
    int? initialFolderId,
    List<PickedPhoto> initialFiles = const [],
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DocumentUploadDialog(
        project: project,
        mode: mode,
        initialFolderId: initialFolderId,
        initialFiles: initialFiles,
      ),
    );
  }

  @override
  ConsumerState<DocumentUploadDialog> createState() =>
      _DocumentUploadDialogState();
}

class _DocumentUploadDialogState extends ConsumerState<DocumentUploadDialog> {
  final List<PickedPhoto> _files = [];
  final _title = TextEditingController();
  final _description = TextEditingController();

  bool _submitting = false;
  String _submittingLabel = 'Uploading…';
  Object? _submitError;
  int? _folderId;
  late String _category;

  @override
  void initState() {
    super.initState();
    _folderId = widget.initialFolderId;
    _category = widget.mode == UploadDialogMode.photos ? 'Photos' : 'Other';
    _files.addAll(widget.initialFiles);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickMore() async {
    final picked = await FolderDropZone.pickFiles(
      imagesOnly: widget.mode == UploadDialogMode.photos,
    );
    if (picked.isNotEmpty) setState(() => _files.addAll(picked));
  }

  /// Test hook — inject picked files without the OS file picker.
  @visibleForTesting
  void debugAddPhotos(List<PickedPhoto> photos) {
    setState(() => _files.addAll(photos));
  }

  Future<void> _submit() async {
    if (_files.isEmpty) {
      setState(() => _submitError = widget.mode == UploadDialogMode.photos
          ? 'Pick at least one photo to upload.'
          : 'Pick at least one file to upload.');
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
      _submittingLabel =
          'Uploading ${_files.length} file${_files.length == 1 ? '' : 's'}…';
    });

    try {
      final uploaded = await ref.read(fileUploaderProvider).uploadAll(_files);
      if (!mounted) return;
      setState(() => _submittingLabel = 'Saving document…');

      final title = _title.text.trim().isEmpty
          ? _defaultTitle()
          : _title.text.trim();
      final input = DocumentInput(
        title: title,
        projectId: widget.project.id,
        files: uploaded,
        category: _category,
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
    final n = _files.length;
    final kind = widget.mode == UploadDialogMode.photos ? 'Photos' : 'Files';
    return '$kind · $d · $n item${n == 1 ? '' : 's'}';
  }

  String _pad(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final foldersAsync = ref.watch(foldersByProjectProvider(widget.project.id));
    final maxW = AppBreakpoints.dialogMaxWidth(context);

    return Dialog(
      insetPadding: AppBreakpoints.dialogInsets(context),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
              child: Row(
                children: [
                  Icon(
                    widget.mode == UploadDialogMode.photos
                        ? Icons.add_photo_alternate_outlined
                        : Icons.upload_file_outlined,
                    size: 18,
                    color: AppColors.navy,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.mode == UploadDialogMode.photos
                              ? 'Upload photos'
                              : 'Upload files',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${widget.project.projectNumber}  ·  ${widget.project.name}',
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
            ),
            const Divider(height: 1),
            Flexible(
              child: foldersAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Could not load folders: $e'),
                ),
                data: (folders) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _title,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: 'Title (optional)',
                          hintText: _defaultTitle(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (widget.mode == UploadDialogMode.files)
                        DropdownButtonFormField<String>(
                          value: _category,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            isDense: true,
                          ),
                          items: [
                            for (final c in kDocumentCategories)
                              DropdownMenuItem(value: c, child: Text(c)),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _category = v);
                          },
                        ),
                      if (widget.mode == UploadDialogMode.files)
                        const SizedBox(height: 8),
                      TextField(
                        controller: _description,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Description (optional)',
                        ),
                      ),
                      const SizedBox(height: 12),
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
                                  if (mounted) setState(() {});
                                },
                          icon: const Icon(Icons.create_new_folder_outlined,
                              size: 16),
                          label: const Text('New folder'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (widget.mode == UploadDialogMode.photos)
                        PhotoPickerField(
                          photos: _files,
                          enabled: !_submitting,
                          onAdd: (p) => setState(() => _files.addAll(p)),
                          onRemoveAt: (i) =>
                              setState(() => _files.removeAt(i)),
                        )
                      else
                        _FileList(
                          files: _files,
                          enabled: !_submitting,
                          onAdd: _pickMore,
                          onRemoveAt: (i) =>
                              setState(() => _files.removeAt(i)),
                        ),
                      if (_submitError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Upload failed: $_submitError',
                          style: TextStyle(
                            color: Colors.red.shade800,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.cloud_upload_outlined, size: 16),
                    label: Text(_submitting
                        ? _submittingLabel
                        : widget.mode == UploadDialogMode.photos
                            ? 'Upload ${_files.length} photo${_files.length == 1 ? '' : 's'}'
                            : 'Upload ${_files.length} file${_files.length == 1 ? '' : 's'}'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileList extends StatelessWidget {
  const _FileList({
    required this.files,
    required this.onAdd,
    required this.onRemoveAt,
    this.enabled = true,
  });

  final List<PickedPhoto> files;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemoveAt;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Files',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Text('${files.length}',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
            const Spacer(),
            TextButton.icon(
              onPressed: enabled ? onAdd : null,
              icon: const Icon(Icons.attach_file, size: 16),
              label: const Text('Add files'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (files.isEmpty)
          const Text('No files selected yet.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
        else
          ...List.generate(files.length, (i) {
            final f = files[i];
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.insert_drive_file_outlined, size: 18),
              title: Text(f.name, style: const TextStyle(fontSize: 12.5)),
              trailing: enabled
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () => onRemoveAt(i),
                    )
                  : null,
            );
          }),
      ],
    );
  }
}
