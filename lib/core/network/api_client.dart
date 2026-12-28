import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_config.dart';

Dio createApiClient({Map<String, dynamic>? headers}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      headers: headers,
    ),
  );

  if (kDebugMode) {
    dio.interceptors.add(SafeApiLogger());
  }

  return dio;
}

/// Debug-only HTTP log. Keeps method, path, status, and error type.
/// Does not log headers, bodies, tokens, passwords, coordinates, or query values.
class SafeApiLogger extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint('${options.method} ${options.uri.path}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    debugPrint(
      '${response.requestOptions.method} ${response.requestOptions.uri.path} '
      '${response.statusCode}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final status = err.response?.statusCode;
    final statusText = status == null ? '' : ' $status';
    debugPrint(
      '${err.requestOptions.method} ${err.requestOptions.uri.path}$statusText '
      '${err.type}',
    );
    handler.next(err);
  }
}
