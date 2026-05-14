import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// A locally-picked image that hasn't been uploaded yet.
class PickedPhoto {
  PickedPhoto({required this.name, required this.bytes, required this.mimeType});

  final String name;
  final Uint8List bytes;
  final String mimeType;

  int get size => bytes.length;
}

/// Pickable photo strip used by both the Daily Report form and the project
/// Files & Photos tab. Shows thumbnails of the queued photos with remove
/// buttons + an "Add photos" tile. Uploading happens on submit by the parent.
class PhotoPickerField extends StatelessWidget {
  const PhotoPickerField({
    super.key,
    required this.photos,
    required this.onAdd,
    required this.onRemoveAt,
    this.label = 'Photos',
    this.hint = 'Tap a thumbnail to remove. Photos upload when you save.',
    this.tileSize = 96,
    this.enabled = true,
  });

  final List<PickedPhoto> photos;
  final ValueChanged<List<PickedPhoto>> onAdd;
  final ValueChanged<int> onRemoveAt;
  final String label;
  final String hint;
  final double tileSize;
  final bool enabled;

  Future<void> _pick() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      allowMultiple: true,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = <PickedPhoto>[];
    for (final f in result.files) {
      final bytes = f.bytes;
      if (bytes == null || bytes.isEmpty) continue;
      picked.add(PickedPhoto(
        name: f.name,
        bytes: bytes,
        mimeType: _guessMime(f.name),
      ));
    }
    if (picked.isNotEmpty) onAdd(picked);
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
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(width: 8),
            Text('${photos.length}',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < photos.length; i++)
              _Thumb(
                photo: photos[i],
                size: tileSize,
                onRemove: enabled ? () => onRemoveAt(i) : null,
              ),
            _AddTile(size: tileSize, onTap: enabled ? _pick : null),
          ],
        ),
        const SizedBox(height: 4),
        Text(hint,
            style:
                const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.photo, required this.size, this.onRemove});
  final PickedPhoto photo;
  final double size;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.memory(
            photo.bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
          ),
        ),
        if (onRemove != null)
          Positioned(
            right: 2,
            top: 2,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.close, color: Colors.white, size: 14),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.size, this.onTap});
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: disabled ? AppColors.divider : AppColors.navy,
            style: BorderStyle.solid,
          ),
          color: disabled ? AppColors.surface : AppColors.background,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_a_photo_outlined,
                size: 22,
                color: disabled ? AppColors.textSecondary : AppColors.navy),
            const SizedBox(height: 4),
            Text('Add photos',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: disabled ? AppColors.textSecondary : AppColors.navy)),
          ],
        ),
      ),
    );
  }
}
