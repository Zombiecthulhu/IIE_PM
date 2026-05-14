import 'package:dio/dio.dart';

import '../core/baserow_env.dart';
import '../core/constants.dart';

/// Result of a lightweight API probe (TCP + HTTP handshake).
///
/// [receivedResponse] indicates the host answered with an HTTP status (reachable).
/// Compare to [hadConnectionFailure] when the transport failed.
final class BaserowPingResult {
  const BaserowPingResult({
    required this.receivedResponse,
    required this.statusCode,
    this.hadConnectionFailure = false,
    this.errorMessage,
  });

  /// At least one byte of HTTP came back from the configured API origin.
  final bool receivedResponse;
  final int? statusCode;
  final bool hadConnectionFailure;
  final String? errorMessage;

  bool get looksOnline => receivedResponse || !hadConnectionFailure && statusCode != null;
}

/// One-shot ping using the same origin as REST; does **not** require success body.
Future<BaserowPingResult> pingBaserow({String? authorizationHeader}) async {
  final dio = Dio(
    BaseOptions(
      baseUrl: BaserowEnv.apiBaseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      validateStatus: (_) => true,
      headers: {
        if (authorizationHeader != null && authorizationHeader.isNotEmpty)
          'Authorization': authorizationHeader,
      },
    ),
  );
  try {
    final useDatabasePing = authorizationHeader != null &&
        authorizationHeader.startsWith('Token ');
    final path = useDatabasePing
        ? '${AppConstants.tableRowsEndpoint(AppConstants.projectsTableId)}?size=1'
        : 'user/account/';
    final res = await dio.get<Map<String, dynamic>>(path);
    return BaserowPingResult(
      receivedResponse: true,
      statusCode: res.statusCode,
    );
  } on DioException catch (e) {
    final code = e.response?.statusCode;
    if (e.response != null) {
      return BaserowPingResult(
        receivedResponse: true,
        statusCode: code,
      );
    }
    final ct = e.type;
    final transport = ct == DioExceptionType.connectionTimeout ||
        ct == DioExceptionType.connectionError ||
        ct == DioExceptionType.receiveTimeout ||
        ct == DioExceptionType.sendTimeout;
    return BaserowPingResult(
      receivedResponse: false,
      statusCode: code,
      hadConnectionFailure: transport,
      errorMessage: '$e',
    );
  }
}
