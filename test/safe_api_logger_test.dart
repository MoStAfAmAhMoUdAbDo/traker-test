import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traking_bacground_app_test/core/network/api_client.dart';

class _FakeAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.path.contains('login')) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'Bearer secret-token password=secret lat=30.0',
      );
    }
    return ResponseBody.fromString(
      '{"token":"secret-token","lat":30.04,"lng":31.23,"password":"secret"}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    'debug logger keeps method, path, status, and error type only',
    () async {
      final lines = <String>[];
      final original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) {
          lines.add(message);
        }
      };
      addTearDown(() {
        debugPrint = original;
      });

      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
        ..httpClientAdapter = _FakeAdapter();
      dio.interceptors.add(SafeApiLogger());

      await dio.post<dynamic>(
        '/api/v1/tracker/location/ping',
        queryParameters: {'token': 'secret-token', 'lat': '30.04'},
        data: {'password': 'secret', 'lat': 30.04, 'lng': 31.23},
        options: Options(headers: {'Authorization': 'Bearer secret-token'}),
      );

      try {
        await dio.post<dynamic>(
          '/api/auth/login',
          queryParameters: {'fail': '1'},
          data: {'password': 'secret'},
        );
      } on DioException {
        // Expected. The logger must not print the exception message.
      }

      final output = lines.join('\n');
      expect(output, contains('POST /api/v1/tracker/location/ping'));
      expect(output, contains('200'));
      expect(output, contains('POST /api/auth/login'));
      expect(output, contains('DioExceptionType.connectionError'));
      expect(output, isNot(contains('secret-token')));
      expect(output, isNot(contains('Bearer')));
      expect(output, isNot(contains('password')));
      expect(output, isNot(contains('secret')));
      expect(output, isNot(contains('30.04')));
      expect(output, isNot(contains('31.23')));
      expect(output, isNot(contains('Authorization')));
      expect(output, isNot(contains('token=')));
      expect(output, isNot(contains('lat=')));
    },
  );
}
