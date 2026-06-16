import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'photo_picker_field.dart';

/// OS file drop wrapper (web/desktop). On mobile, passes through [child].
class FolderDropZone extends StatefulWidget {
  const FolderDropZone({
    super.key,
    required this.child,
    required this.onFilesDropped,
    this.enabled = true,
  });

  final Widget child;
  final ValueChanged<List<PickedPhoto>> onFilesDropped;
  final bool enabled;

  static Future<List<PickedPhoto>> pickFiles({bool imagesOnly = false}) async {
    final result = await FilePicker.pickFiles(
      type: imagesOnly ? FileType.image : FileType.custom,
      allowedExtensions: imagesOnly
          ? null
          : [
              'pdf',
              'png',
              'jpg',
              'jpeg',
              'gif',
              'webp',
              'heic',
              'dwg',
              'doc',
              'docx',
              'xls',
              'xlsx',
              'txt',
              'csv',
            ],
      allowMultiple: true,
      withData: true,
    );
    if (result == null) return const [];
    final out = <PickedPhoto>[];
    for (final f in result.files) {
      final bytes = f.bytes;
      if (bytes == null || bytes.isEmpty) continue;
      out.add(PickedPhoto(
        name: f.name,
        bytes: bytes,
        mimeType: _guessMime(f.name),
      ));
    }
    return out;
  }

  static String _guessMime(String name) {
    final ext = name.split('.').last.toLowerCase();
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      case 'pdf':
        return 'application/pdf';
      case 'dwg':
        return 'image/vnd.dwg';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  @override
  State<FolderDropZone> createState() => _FolderDropZoneState();
}

class _FolderDropZoneState extends State<FolderDropZone> {
  var _hovering = false;

  bool get _supportsDrop =>
      widget.enabled &&
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  @override
  Widget build(BuildContext context) {
    if (!_supportsDrop) return widget.child;

    return DropTarget(
      onDragEntered: (_) => setState(() => _hovering = true),
      onDragExited: (_) => setState(() => _hovering = false),
      onDragDone: (detail) async {
        setState(() => _hovering = false);
        final picked = <PickedPhoto>[];
        for (final f in detail.files) {
          final bytes = await f.readAsBytes();
          if (bytes.isEmpty) continue;
          picked.add(PickedPhoto(
            name: f.name,
            bytes: bytes,
            mimeType: FolderDropZone._guessMime(f.name),
          ));
        }
        if (picked.isNotEmpty && mounted) widget.onFilesDropped(picked);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_hovering)
            IgnorePointer(
              child: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.accent, width: 2),
                  borderRadius: BorderRadius.circular(8),
                  color: AppColors.accent.withValues(alpha: 0.08),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'Drop files to upload',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
