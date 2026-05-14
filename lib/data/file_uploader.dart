import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/project/widgets/photo_picker_field.dart';
import 'baserow_client.dart';

final fileUploaderProvider = Provider<FileUploader>(
  (ref) => FileUploader(ref.watch(baserowClientProvider)),
);

/// Thin wrapper around [BaserowClient.uploadUserFile] that converts a list of
/// locally-picked images into Baserow [UploadedFile] descriptors. Uploads run
/// sequentially to avoid hammering the server with parallel multiparts; if any
/// upload fails the error propagates and partial successes are returned via
/// [UploadException.uploaded].
class FileUploader {
  FileUploader(this._client);
  final BaserowClient _client;

  Future<List<UploadedFile>> uploadAll(List<PickedPhoto> photos) async {
    final out = <UploadedFile>[];
    for (final p in photos) {
      try {
        final json = await _client.uploadUserFile(
          bytes: p.bytes,
          fileName: p.name,
          mimeType: p.mimeType,
        );
        out.add(UploadedFile.fromBaserow(json));
      } catch (e) {
        throw UploadException(
          message: 'Upload failed for "${p.name}": $e',
          uploaded: out,
          failedAt: out.length,
        );
      }
    }
    return out;
  }
}

class UploadException implements Exception {
  UploadException({
    required this.message,
    required this.uploaded,
    required this.failedAt,
  });

  final String message;
  final List<UploadedFile> uploaded;
  final int failedAt;

  @override
  String toString() => message;
}
