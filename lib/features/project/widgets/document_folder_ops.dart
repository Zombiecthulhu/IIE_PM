import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/documents_repository.dart';
import '../../../models/document.dart';
import '../../../models/project.dart';
import '../../../state/project_data_providers.dart';

/// Move a document row to another folder (or uncategorized). Updates Baserow
/// link only — does not duplicate files.
Future<bool> moveDocumentToFolder(
  BuildContext context,
  WidgetRef ref, {
  required Project project,
  required Document doc,
  required int? folderId,
}) async {
  final target = folderId ?? 0;
  if (doc.folderId == target) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Already in this folder')),
      );
    }
    return false;
  }

  try {
    await ref.read(documentsRepositoryProvider).setFolder(
          documentId: doc.id,
          folderId: folderId,
        );
    ref.invalidate(documentsByProjectProvider(project.id));
    if (context.mounted) {
      final msg = target == 0 ? 'Removed from folder' : 'Moved to folder';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.statusActive,
        ),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Move failed: $e'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
    return false;
  }
}

Future<void> showRenameDocumentSheet(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  required Document doc,
}) async {
  final titleCtrl = TextEditingController(text: doc.title);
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
              'Rename file',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Title',
                isDense: true,
              ),
              textCapitalization: TextCapitalization.sentences,
              autofocus: true,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                if (title.isEmpty) return;
                try {
                  await ref.read(documentsRepositoryProvider).updateTitle(
                        documentId: doc.id,
                        title: title,
                      );
                  if (context.mounted) {
                    ref.invalidate(documentsByProjectProvider(project.id));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('File renamed')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Rename failed: $e')),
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
    titleCtrl.dispose();
  }
}

Future<void> showDeleteDocumentConfirm(
  BuildContext context,
  WidgetRef ref,
  Project project, {
  required Document doc,
}) async {
  final label = doc.title.isEmpty ? 'this file' : '"${doc.title}"';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete file?'),
      content: Text(
        'Remove $label from this project? The uploaded file will be deleted '
        'from the document library.',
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
    await ref.read(documentsRepositoryProvider).delete(documentId: doc.id);
    if (context.mounted) {
      ref.invalidate(documentsByProjectProvider(project.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File deleted')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delete failed: $e'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }
}

/// Shared ⋮ menu entries for document rows and photo tiles.
List<PopupMenuEntry<String>> documentActionMenuItems() => const [
      PopupMenuItem(
        value: 'rename',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.drive_file_rename_outline, size: 18),
          title: Text('Rename', style: TextStyle(fontSize: 12)),
        ),
      ),
      PopupMenuItem(
        value: 'move',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.drive_file_move_outline, size: 18),
          title: Text('Move to folder…', style: TextStyle(fontSize: 12)),
        ),
      ),
      PopupMenuItem(
        value: 'delete',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.delete_outline, size: 18),
          title: Text('Delete', style: TextStyle(fontSize: 12)),
        ),
      ),
    ];

