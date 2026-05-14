import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/baserow_media.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/auth_session_notifier.dart';
import 'baserow_image_loader.dart';

/// Shape of a Baserow file-field entry. We keep this loose: Baserow returns
/// `{name, mime_type, size, url, thumbnails: {tiny: {url}, small: {url}, ...}}`.
class FileEntry {
  const FileEntry({
    required this.name,
    required this.url,
    required this.mimeType,
    required this.thumbUrl,
    required this.size,
  });

  final String name;
  final String url;
  final String mimeType;
  final String? thumbUrl;
  final int size;

  bool get isImage => mimeType.startsWith('image/');

  /// Fully qualified URL for this file (Baserow often returns `/media/...`).
  String get resolvedUrl => resolveBaserowFileUrl(url);

  /// Fully qualified thumbnail URL, or null when API did not supply one.
  String? get resolvedThumbUrl {
    final t = thumbUrl;
    if (t == null || t.isEmpty) return null;
    return resolveBaserowFileUrl(t);
  }

  factory FileEntry.fromJson(Map<String, dynamic> json) {
    String? thumb;
    final thumbnails = json['thumbnails'];
    if (thumbnails is Map) {
      final small = thumbnails['small'];
      if (small is Map && small['url'] is String) {
        thumb = small['url'] as String;
      } else {
        final tiny = thumbnails['tiny'];
        if (tiny is Map && tiny['url'] is String) {
          thumb = tiny['url'] as String;
        }
      }
    }
    return FileEntry(
      name: (json['visible_name'] ?? json['name'] ?? '') as String,
      url: (json['url'] ?? '') as String,
      mimeType: (json['mime_type'] ?? '') as String,
      thumbUrl: thumb,
      size: (json['size'] is int) ? json['size'] as int : 0,
    );
  }
}

/// Helper: extract a list of FileEntry from a Baserow file-typed field.
List<FileEntry> parseFileField(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((e) => FileEntry.fromJson(e.cast<String, dynamic>()))
      .toList();
}

/// Square thumbnail. Falls back to a typed icon if not an image or thumb is null.
class FileThumbnail extends ConsumerWidget {
  const FileThumbnail({
    super.key,
    required this.file,
    this.size = 96,
    this.borderRadius = 6,
    this.onTap,
  });

  final FileEntry file;
  final double size;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authHeader = ref.watch(authNotifierProvider).authorizationHeader;
    final radius = BorderRadius.circular(borderRadius);
    final heic = isHeicOrHeifMime(file.mimeType);
    final displayUrl = file.resolvedThumbUrl ?? file.resolvedUrl;
    final inner = file.isImage &&
            displayUrl.isNotEmpty &&
            !heic
        ? baserowDecodedImage(
            resolvedUrl: displayUrl,
            authorizationHeader: authHeader,
            width: size,
            height: size,
            fit: BoxFit.cover,
            borderRadius: borderRadius,
            placeholder: (_, _) => _placeholder(size, Icons.image_outlined),
            errorWidget: (_, _, _) =>
                _placeholder(size, Icons.broken_image_outlined),
          )
        : ClipRRect(
            borderRadius: radius,
            child: _placeholder(
                size,
                heic ? Icons.hd_outlined : _iconFor(file.mimeType)),
          );

    final wrapped = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border.all(color: AppColors.border),
        borderRadius: radius,
      ),
      child: inner,
    );

    if (onTap == null) return wrapped;
    return InkWell(
      borderRadius: radius,
      onTap: onTap,
      child: wrapped,
    );
  }

  Widget _placeholder(double sz, IconData icon) => Container(
        color: AppColors.background,
        alignment: Alignment.center,
        child: Icon(icon, color: AppColors.textSecondary, size: sz * 0.32),
      );

  static IconData _iconFor(String mime) {
    if (mime.startsWith('image/')) return Icons.image_outlined;
    if (mime == 'application/pdf') return Icons.picture_as_pdf_outlined;
    if (mime.contains('word') || mime.endsWith('msword')) {
      return Icons.description_outlined;
    }
    if (mime.contains('excel') || mime.contains('spreadsheet')) {
      return Icons.grid_on_outlined;
    }
    if (mime.startsWith('video/')) return Icons.movie_outlined;
    if (mime.startsWith('audio/')) return Icons.audiotrack_outlined;
    return Icons.insert_drive_file_outlined;
  }
}

/// Full-screen image viewer for tap-to-enlarge.
class FullscreenImageViewer extends ConsumerWidget {
  const FullscreenImageViewer({super.key, required this.file});
  final FileEntry file;

  static Future<void> show(BuildContext context, FileEntry file) {
    return showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => FullscreenImageViewer(file: file),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authHeader = ref.watch(authNotifierProvider).authorizationHeader;
    final heic = isHeicOrHeifMime(file.mimeType);
    final url = file.resolvedUrl;

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              child: !file.isImage
                  ? const Icon(Icons.insert_drive_file_outlined,
                      color: Colors.white, size: 80)
                  : heic
                      ? _HeicViewerHint(
                          name: file.name,
                          openUrl: url,
                        )
                      : SizedBox(
                          width: MediaQuery.sizeOf(context).width * 0.92,
                          height: MediaQuery.sizeOf(context).height * 0.85,
                          child: Center(
                            child: baserowDecodedImage(
                              resolvedUrl: url,
                              authorizationHeader: authHeader,
                              width: MediaQuery.sizeOf(context).width * 0.92,
                              height:
                                  MediaQuery.sizeOf(context).height * 0.85,
                              fit: BoxFit.contain,
                              placeholder: (_, _) => const SizedBox(
                                width: 120,
                                height: 120,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white54,
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                              errorWidget: (_, _, _) => Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.broken_image_outlined,
                                      color: Colors.white70, size: 64),
                                  const SizedBox(height: 12),
                                  TextButton.icon(
                                    onPressed: () async {
                                      final uri = Uri.tryParse(url);
                                      if (uri != null) {
                                        await launchUrl(
                                          uri,
                                          mode: LaunchMode.platformDefault,
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.open_in_new,
                                        color: Colors.white70, size: 18),
                                    label: const Text(
                                      'Try opening in browser',
                                      style:
                                          TextStyle(color: Colors.white70),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                file.name,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeicViewerHint extends StatelessWidget {
  const _HeicViewerHint({required this.name, required this.openUrl});

  final String name;
  final String openUrl;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.image_not_supported_outlined,
              color: Colors.white70, size: 56),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const Text(
            'HEIC/HEIF previews are not supported in the browser. Open the original file instead.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              final uri = Uri.tryParse(openUrl);
              if (uri != null) {
                await launchUrl(uri, mode: LaunchMode.platformDefault);
              }
            },
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('Open file'),
          ),
        ],
      ),
    );
  }
}
