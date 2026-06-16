import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import 'document_folder_ops.dart';
import 'folder_drop_zone.dart';
import 'photo_picker_field.dart';
import 'folder_tree_nav.dart';

/// Two-column (rail + body) or stacked layout for folder-scoped project tabs.
class ProjectFilesWorkspace extends ConsumerWidget {
  const ProjectFilesWorkspace({
    super.key,
    required this.project,
    required this.folders,
    required this.documents,
    required this.scopeId,
    required this.onScope,
    required this.onNewFolder,
    required this.header,
    required this.body,
    required this.onFilesDropped,
  });

  final Project project;
  final List<DocumentFolder> folders;
  final List<Document> documents;
  final int? scopeId;
  final ValueChanged<int?> onScope;
  final VoidCallback onNewFolder;
  final Widget header;
  final Widget body;
  final ValueChanged<List<PickedPhoto>> onFilesDropped;

  Future<void> _moveDoc(
    BuildContext context,
    WidgetRef ref,
    Document doc,
    int? folderId,
  ) async {
    await moveDocumentToFolder(
      context,
      ref,
      project: project,
      doc: doc,
      folderId: folderId,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, c) {
        final wide = AppBreakpoints.useFolderPanelRail(c.maxWidth);
        final pad = AppBreakpoints.pageHorizontalPadding(c.maxWidth);

        final dropBody = FolderDropZone(
          onFilesDropped: (files) => onFilesDropped(files),
          child: body,
        );

        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 252,
                child: Card(
                  margin: EdgeInsets.fromLTRB(pad, pad, 0, pad),
                  child: ProjectFolderSidebar(
                    project: project,
                    folders: folders,
                    documents: documents,
                    selectedId: scopeId,
                    onSelect: onScope,
                    onNewFolder: onNewFolder,
                    onDocumentDropped: (doc, fid) =>
                        _moveDoc(context, ref, doc, fid),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(pad, pad, pad, 0),
                      child: header,
                    ),
                    Expanded(child: dropBody),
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
              padding: EdgeInsets.fromLTRB(pad, pad, pad, 0),
              child: header,
            ),
            Expanded(child: dropBody),
          ],
        );
      },
    );
  }
}
