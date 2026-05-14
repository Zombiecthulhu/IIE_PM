import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/document_folders_repository.dart';
import '../../../data/documents_repository.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import 'folder_tree_nav.dart';

/// Create a new row in Document Folders (783). [parentFolderId] is optional.
Future<void> showNewFolderSheet(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  int? parentFolderId,
  required List<DocumentFolder> allFolders,
}) async {
  final nameCtrl = TextEditingController();
  var chosenParent = parentFolderId;
  final suggestions = [
    'Drawings',
    'Revisions',
    'IFC / Issued for Construction',
    'Site photos',
    'By area — Building A',
    'Submittals',
    'RFIs & correspondence',
  ];

  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (context, setModal) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.create_new_folder_outlined,
                          size: 20, color: AppColors.navy),
                      const SizedBox(width: 8),
                      const Text(
                        'New folder',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  Text(
                    'Organize by discipline, revision, location, or anything you like. Subfolders nest under a parent.',
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: AppColors.textSecondary.withValues(alpha: 0.95)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Folder name',
                      hintText: 'e.g. Rev C — MEP sheets',
                      isDense: true,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Quick ideas',
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.4),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in suggestions)
                        ActionChip(
                          label: Text(s, style: const TextStyle(fontSize: 11)),
                          onPressed: () {
                            nameCtrl.text = s;
                            setModal(() {});
                          },
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    value: chosenParent,
                    decoration: const InputDecoration(
                      labelText: 'Inside folder (optional)',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('— Project root (top level) —',
                            style: TextStyle(fontSize: 12)),
                      ),
                      for (final f in [...allFolders]
                        ..sort((a, b) => a.name
                            .toLowerCase()
                            .compareTo(b.name.toLowerCase())))
                        DropdownMenuItem<int?>(
                          value: f.id,
                          child: Text(
                            '${('  ' * folderTreeIndent(allFolders, f.id))}${f.name}',
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setModal(() => chosenParent = v),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      try {
                        await ref
                            .read(documentFoldersRepositoryProvider)
                            .create(
                              projectId: project.id,
                              name: name,
                              parentId: chosenParent,
                            );
                        if (context.mounted) {
                          ref.invalidate(foldersByProjectProvider(project.id));
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Folder “$name” created'),
                              backgroundColor: AppColors.statusActive,
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Could not create folder: $e'),
                              backgroundColor: Colors.red.shade800,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Create folder'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  } finally {
    nameCtrl.dispose();
  }
}

extension DocumentFolderPath on DocumentFolder {
  String pathLabel(List<DocumentFolder> all) =>
      all.pathLabelsFor(id).join(' / ');
}

Future<void> showMoveDocumentSheet(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  required Document doc,
  required List<DocumentFolder> allFolders,
}) async {
  var choice = doc.folderId > 0 ? doc.folderId : null;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 24,
        ),
        child: StatefulBuilder(
          builder: (context, setModal) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  doc.title.isEmpty ? 'Move file' : 'Move "${doc.title}"',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose a folder. Documents stay in the same category; only the folder changes.',
                  style: TextStyle(
                      fontSize: 11.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  value: choice,
                  decoration: const InputDecoration(
                    labelText: 'Folder',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child:
                          Text('— No folder —', style: TextStyle(fontSize: 12)),
                    ),
                    for (final f in [...allFolders]
                      ..sort((a, b) => a.name
                          .toLowerCase()
                          .compareTo(b.name.toLowerCase())))
                      DropdownMenuItem<int?>(
                        value: f.id,
                        child: Text(
                          '${('  ' * folderTreeIndent(allFolders, f.id))}${f.name}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                  onChanged: (v) => setModal(() => choice = v),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () async {
                        try {
                          await ref.read(documentsRepositoryProvider).setFolder(
                                documentId: doc.id,
                                folderId: choice,
                              );
                          if (context.mounted) {
                            ref.invalidate(
                                documentsByProjectProvider(project.id));
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('File moved'),
                                backgroundColor: AppColors.statusActive,
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Move failed: $e'),
                                backgroundColor: Colors.red.shade800,
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
    },
  );
}
