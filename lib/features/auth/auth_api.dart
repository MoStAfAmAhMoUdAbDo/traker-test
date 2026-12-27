import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/json_read.dart';
import 'auth_session.dart';

class AuthApi {
  AuthApi({Dio? dio})
    : _dio =
          dio ??
          createApiClient(
            headers: const {
              'Content-Type': 'application/json',
              'X-Culture': 'en',
              'CompanyId': ApiConfig.companyId,
            },
          );

  final Dio _dio;

  Future<AuthSession> login({
    required String companyName,
    required String username,
    required String password,
  }) async {
    final response = await _dio.post<dynamic>(
      ApiConfig.loginPath,
      data: {
        'CompanyName': companyName,
        'Username': username,
        'Password': password,
      },
      options: Options(headers: const {'CompanyId': ApiConfig.companyId}),
    );

    final body = asStringKeyMap(response.data);
    final success = readJson(body, 'Success', 'success') == true;
    if (!success) {
      throw AuthException(
        (readJson(body, 'Message', 'message') ?? 'Login failed.').toString(),
      );
    }

    final data = asStringKeyMap(readJson(body, 'Data', 'data'));
    final token = (readJson(data, 'Token', 'token') ?? '').toString();
    final refresh = (readJson(data, 'RefreshToken', 'refreshToken') ?? '')
        .toString();
    final userId = (readJson(data, 'UserId', 'userId') ?? '').toString();
    final name = (readJson(data, 'Name', 'name') ?? username).toString();
    final email = (readJson(data, 'Email', 'email') ?? '').toString();
    final isManager = parseIsManager(readJson(data, 'IsManager', 'isManager'));

    if (token.isEmpty || userId.isEmpty) {
      throw const AuthException('Login succeeded without a usable session.');
    }

    return AuthSession(
      token: token,
      refreshToken: refresh,
      userId: userId,
      companyId: ApiConfig.companyId,
      name: name,
      email: email,
      isManager: isManager,
    );
  }

  Future<void> logout({required String token}) async {
    await _dio.post<dynamic>(
      ApiConfig.logoutPath,
      data: const <String, dynamic>{},
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'CompanyId': ApiConfig.companyId,
        },
      ),
    );
  }
}

bool parseIsManager(dynamic value) => value == true;

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
