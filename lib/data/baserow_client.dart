import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/baserow_env.dart';
import '../state/auth_session_notifier.dart';

const int baserowListMaxPageSize = 200;

final baserowClientProvider = Provider<BaserowClient>((ref) {
  ref.watch(authNotifierProvider);
  return BaserowClient(ref);
});

class BaserowClient {
  BaserowClient(this._ref) : dio = _createBareDio() {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final raw = _ref.read(authNotifierProvider).authorizationHeader;
          if (raw != null && raw.isNotEmpty) {
            options.headers['Authorization'] = raw;
          } else {
            options.headers.remove('Authorization');
          }
          handler.next(options);
        },
      ),
    );
  }

  final Ref _ref;
  final Dio dio;

  static Dio _createBareDio() => Dio(
        BaseOptions(
          baseUrl: BaserowEnv.apiBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          responseType: ResponseType.json,
          contentType: Headers.jsonContentType,
        ),
      );

  Future<List<Map<String, dynamic>>> getRows(
    String endpoint, {
    Map<String, dynamic>? query,
  }) async {
    final qp = <String, dynamic>{
      'user_field_names': 'true',
      'size': baserowListMaxPageSize,
      ...?query,
    };
    final rawSize = qp['size'];
    if (rawSize is num) {
      qp['size'] = rawSize.toInt().clamp(1, baserowListMaxPageSize);
    }
    final res =
        await dio.get<Map<String, dynamic>>(endpoint, queryParameters: qp);
    final results = (res.data?['results'] as List?) ?? const [];
    return results
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
  }

  Future<List<Map<String, dynamic>>> getRowsUpTo(
    String endpoint, {
    Map<String, dynamic>? query,
    required int limit,
  }) async {
    if (limit <= 0) return const [];
    final base = <String, dynamic>{...?query}..remove('page');
    final pageSize = math.min(baserowListMaxPageSize, limit);
    base['size'] = pageSize;

    final out = <Map<String, dynamic>>[];
    for (var page = 1; out.length < limit; page++) {
      final qp = <String, dynamic>{
        'user_field_names': 'true',
        ...base,
        if (page > 1) 'page': page,
      };
      final res =
          await dio.get<Map<String, dynamic>>(endpoint, queryParameters: qp);
      final results = (res.data?['results'] as List?) ?? const [];
      final pageRows = results
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
      if (pageRows.isEmpty) break;
      out.addAll(pageRows);
      if (out.length >= limit) break;
      if (pageRows.length < pageSize) break;
    }
    if (out.length > limit) {
      return out.sublist(0, limit);
    }
    return out;
  }

  Future<Map<String, dynamic>> createRow(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    final res = await dio.post<Map<String, dynamic>>(
      endpoint,
      queryParameters: const {'user_field_names': 'true'},
      data: body,
    );
    return (res.data ?? const {}).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> updateRow(
    String tableEndpoint,
    int rowId,
    Map<String, dynamic> body,
  ) async {
    final res = await dio.patch<Map<String, dynamic>>(
      '$tableEndpoint$rowId/',
      queryParameters: const {'user_field_names': 'true'},
      data: body,
    );
    return (res.data ?? const {}).cast<String, dynamic>();
  }

  Future<void> deleteRow(String tableEndpoint, int rowId) async {
    await dio.delete<void>('$tableEndpoint$rowId/');
  }

  Future<Map<String, dynamic>> uploadUserFile({
    required List<int> bytes,
    required String fileName,
    String? mimeType,
  }) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: fileName,
        contentType: mimeType == null ? null : DioMediaType.parse(mimeType),
      ),
    });
    final res = await dio.post<Map<String, dynamic>>(
      'user-files/upload-file/',
      data: form,
      options: Options(contentType: 'multipart/form-data'),
    );
    return (res.data ?? const {}).cast<String, dynamic>();
  }
}

class UploadedFile {
  const UploadedFile({
    required this.name,
    required this.visibleName,
    required this.url,
    required this.mimeType,
    required this.isImage,
    required this.size,
  });

  final String name;
  final String visibleName;
  final String url;
  final String mimeType;
  final bool isImage;
  final int size;

  Map<String, dynamic> toFileFieldEntry() => {
        'name': name,
        'visible_name': visibleName,
      };

  factory UploadedFile.fromBaserow(Map<String, dynamic> json) {
    return UploadedFile(
      name: (json['name'] ?? '').toString(),
      visibleName:
          (json['original_name'] ?? json['name'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      mimeType: (json['mime_type'] ?? '').toString(),
      isImage: json['is_image'] == true,
      size: (json['size'] is num) ? (json['size'] as num).toInt() : 0,
    );
  }
}
