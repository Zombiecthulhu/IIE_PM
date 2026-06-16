import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/document_folders_repository.dart';
import '../../../data/documents_repository.dart';
import '../../../models/document.dart';
import '../../../models/document_folder.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';
import 'document_folder_ops.dart';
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

/// Folder row actions: rename, subfolder, reparent, delete.
Future<void> showFolderActionsMenu(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  required DocumentFolder folder,
  required List<DocumentFolder> allFolders,
  required List<Document> documents,
}) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              folder.name,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.drive_file_rename_outline),
            title: const Text('Rename'),
            onTap: () => Navigator.pop(ctx, 'rename'),
          ),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: const Text('New subfolder'),
            onTap: () => Navigator.pop(ctx, 'subfolder'),
          ),
          ListTile(
            leading: const Icon(Icons.drive_file_move_outline),
            title: const Text('Move folder…'),
            onTap: () => Navigator.pop(ctx, 'reparent'),
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: Colors.red.shade700),
            title: Text('Delete', style: TextStyle(color: Colors.red.shade700)),
            onTap: () => Navigator.pop(ctx, 'delete'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || action == null) return;
  switch (action) {
    case 'rename':
      await showEditFolderSheet(
        context,
        ref,
        project,
        folder: folder,
        allFolders: allFolders,
      );
    case 'subfolder':
      await showNewFolderSheet(
        context,
        ref,
        project,
        parentFolderId: folder.id,
        allFolders: allFolders,
      );
    case 'reparent':
      await showReparentFolderSheet(
        context,
        ref,
        project,
        folder: folder,
        allFolders: allFolders,
      );
    case 'delete':
      await showDeleteFolderConfirm(
        context,
        ref,
        project,
        folder: folder,
        allFolders: allFolders,
        documents: documents,
      );
  }
}

/// Quick actions for the currently scoped folder (rename / move / delete).
class FolderScopeToolbar extends ConsumerWidget {
  const FolderScopeToolbar({
    super.key,
    required this.project,
    required this.folders,
    required this.documents,
    required this.scopeId,
  });

  final Project project;
  final List<DocumentFolder> folders;
  final List<Document> documents;
  final int? scopeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (scopeId == null) return const SizedBox.shrink();
    final folder = folders.where((f) => f.id == scopeId).firstOrNull;
    if (folder == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          OutlinedButton.icon(
            onPressed: () => showEditFolderSheet(
              context,
              ref,
              project,
              folder: folder,
              allFolders: folders,
            ),
            icon: const Icon(Icons.drive_file_rename_outline, size: 14),
            label: const Text('Rename', style: TextStyle(fontSize: 11.5)),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => showFolderActionsMenu(
              context,
              ref,
              project,
              folder: folder,
              allFolders: folders,
              documents: documents,
            ),
            icon: const Icon(Icons.more_horiz, size: 14),
            label: const Text('Folder options', style: TextStyle(fontSize: 11.5)),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rename, reparent, or delete an existing folder (783).
Future<void> showEditFolderSheet(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  required DocumentFolder folder,
  required List<DocumentFolder> allFolders,
}) async {
  final nameCtrl = TextEditingController(text: folder.name);
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Rename folder',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Folder name',
                isDense: true,
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                try {
                  await ref.read(documentFoldersRepositoryProvider).updateName(
                        folderId: folder.id,
                        name: nameCtrl.text,
                      );
                  if (context.mounted) {
                    ref.invalidate(foldersByProjectProvider(project.id));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Folder renamed')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('$e')),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  } finally {
    nameCtrl.dispose();
  }
}

Future<void> showReparentFolderSheet(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  required DocumentFolder folder,
  required List<DocumentFolder> allFolders,
}) async {
  var chosenParent = folder.parentId > 0 ? folder.parentId : null;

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
            final candidates = allFolders
                .where((f) =>
                    f.id != folder.id &&
                    !allFolders.subtreeFolderIds(folder.id).contains(f.id))
                .toList()
              ..sort((a, b) =>
                  a.name.toLowerCase().compareTo(b.name.toLowerCase()));

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Move folder “${folder.name}”',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  value: chosenParent,
                  decoration: const InputDecoration(
                    labelText: 'Parent folder',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('— Project root —',
                          style: TextStyle(fontSize: 12)),
                    ),
                    for (final f in candidates)
                      DropdownMenuItem<int?>(
                        value: f.id,
                        child: Text(
                          '${('  ' * folderTreeIndent(allFolders, f.id))}${f.name}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                  onChanged: (v) => setModal(() => chosenParent = v),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    try {
                      await ref
                          .read(documentFoldersRepositoryProvider)
                          .updateParent(
                            folderId: folder.id,
                            allFolders: allFolders,
                            parentId: chosenParent,
                          );
                      if (context.mounted) {
                        ref.invalidate(foldersByProjectProvider(project.id));
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Folder moved')),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$e')),
                        );
                      }
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

Future<void> showDeleteFolderConfirm(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  required DocumentFolder folder,
  required List<DocumentFolder> allFolders,
  required List<Document> documents,
}) async {
  final childCount =
      allFolders.where((f) => f.parentId == folder.id).length;
  final docCount = documents.where((d) => d.folderId == folder.id).length;
  if (childCount > 0 || docCount > 0) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cannot delete folder'),
        content: Text(
          '“${folder.name}” is not empty.\n\n'
          '${childCount > 0 ? '• $childCount subfolder${childCount == 1 ? '' : 's'}\n' : ''}'
          '${docCount > 0 ? '• $docCount file${docCount == 1 ? '' : 's'}\n' : ''}'
          '\nMove or remove contents first, then delete.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return;
  }

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete folder?'),
      content: Text(
        'Only empty folders can be deleted. “${folder.name}” will be removed '
        'if it has no subfolders or files.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;

  try {
    await ref.read(documentFoldersRepositoryProvider).delete(
          folderId: folder.id,
          allFolders: allFolders,
          documents: documents,
        );
    if (context.mounted) {
      ref.invalidate(foldersByProjectProvider(project.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Folder deleted')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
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
                        final ok = await moveDocumentToFolder(
                          context,
                          ref,
                          project: project,
                          doc: doc,
                          folderId: choice,
                        );
                        if (ok && context.mounted) Navigator.pop(ctx);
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
