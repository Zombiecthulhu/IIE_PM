import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import 'document_upload_dialog.dart';
import 'photo_picker_field.dart';

/// FAB + overflow menu for project file tabs.
class ProjectFilesFab extends StatelessWidget {
  const ProjectFilesFab({
    super.key,
    required this.project,
    required this.onUploadFiles,
    required this.onUploadPhotos,
    required this.onNewFolder,
    this.heroTag,
  });

  final Project project;
  final VoidCallback onUploadFiles;
  final VoidCallback onUploadPhotos;
  final VoidCallback onNewFolder;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        PopupMenuButton<String>(
          tooltip: 'More actions',
          onSelected: (v) {
            switch (v) {
              case 'files':
                onUploadFiles();
              case 'photos':
                onUploadPhotos();
              case 'folder':
                onNewFolder();
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'files',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.upload_file_outlined, size: 18),
                title: Text('Upload files', style: TextStyle(fontSize: 13)),
              ),
            ),
            PopupMenuItem(
              value: 'photos',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.add_photo_alternate_outlined, size: 18),
                title: Text('Upload photos', style: TextStyle(fontSize: 13)),
              ),
            ),
            PopupMenuItem(
              value: 'folder',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.create_new_folder_outlined, size: 18),
                title: Text('New folder', style: TextStyle(fontSize: 13)),
              ),
            ),
          ],
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.all(10),
            child: const Icon(Icons.more_horiz, color: AppColors.navy),
          ),
        ),
        FloatingActionButton.extended(
          heroTag: heroTag ?? 'files-fab-${project.id}',
          onPressed: onUploadFiles,
          icon: const Icon(Icons.cloud_upload_outlined),
          label: const Text('Upload'),
        ),
      ],
    );
  }
}

Future<void> handleDroppedFiles(
  BuildContext context,
  Project project, {
  required List<PickedPhoto> files,
  int? folderId,
  bool photosOnly = false,
}) async {
  if (files.isEmpty) return;
  await DocumentUploadDialog.show(
    context,
    project,
    mode: photosOnly ? UploadDialogMode.photos : UploadDialogMode.files,
    initialFolderId: folderId,
    initialFiles: files,
  );
}
