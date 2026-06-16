import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import 'folder_tree_nav.dart';

/// Shared folder rail / bottom-sheet entry for Documents and Files & Photos tabs.
class ProjectFolderPanel extends ConsumerWidget {
  const ProjectFolderPanel({
    super.key,
    required this.project,
    required this.folders,
    required this.documents,
    required this.selectedId,
    required this.onSelect,
    required this.onNewFolder,
    required this.onDocumentDropped,
    this.startCollapsedOnPhone = true,
  });

  final Project project;
  final List<DocumentFolder> folders;
  final List<Document> documents;
  final int? selectedId;
  final ValueChanged<int?> onSelect;
  final VoidCallback onNewFolder;
  final Future<void> Function(Document doc, int? folderId) onDocumentDropped;
  final bool startCollapsedOnPhone;

  static Future<void> openTreeSheet(
    BuildContext context,
    WidgetRef ref, {
    required Project project,
    required List<DocumentFolder> folders,
    required List<Document> documents,
    required int? selectedId,
    required ValueChanged<int?> onSelect,
    required VoidCallback onNewFolder,
    required Future<void> Function(Document doc, int? folderId) onDocumentDropped,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        builder: (_, scroll) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: ProjectFolderTree(
                  project: project,
                  folders: folders,
                  documents: documents,
                  selectedId: selectedId,
                  onSelect: (id) {
                    onSelect(id);
                    Navigator.pop(ctx);
                  },
                  onNewFolder: onNewFolder,
                  onDocumentDropped: onDocumentDropped,
                  scrollController: scroll,
                  startCollapsed: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = MediaQuery.sizeOf(context).width;
    final rail = AppBreakpoints.useFolderPanelRail(w);

    if (rail) {
      return ProjectFolderTree(
        project: project,
        folders: folders,
        documents: documents,
        selectedId: selectedId,
        onSelect: onSelect,
        onNewFolder: onNewFolder,
        onDocumentDropped: onDocumentDropped,
        startCollapsed: false,
      );
    }

    return OutlinedButton.icon(
      onPressed: () => openTreeSheet(
        context,
        ref,
        project: project,
        folders: folders,
        documents: documents,
        selectedId: selectedId,
        onSelect: onSelect,
        onNewFolder: onNewFolder,
        onDocumentDropped: onDocumentDropped,
      ),
      icon: const Icon(Icons.account_tree_outlined, size: 16),
      label: Text(
        selectedId == null
            ? 'Browse folders'
            : folders.pathLabelsFor(selectedId!).join(' / '),
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    );
  }
}
