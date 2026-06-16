import 'package:flutter/material.dart';

import '../../../models/project.dart';
import 'document_upload_dialog.dart';

/// Thin wrapper — delegates to [DocumentUploadDialog] in photo mode.
class PhotoUploadDialog extends StatelessWidget {
  const PhotoUploadDialog({super.key, required this.project});
  final Project project;

  static Future<bool?> show(BuildContext context, Project project) {
    return DocumentUploadDialog.show(
      context,
      project,
      mode: UploadDialogMode.photos,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DocumentUploadDialog(project: project, mode: UploadDialogMode.photos);
  }
}
