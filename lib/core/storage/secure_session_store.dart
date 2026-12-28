import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureSessionStore {
  SecureSessionStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'auth_token';
  static const _refreshKey = 'auth_refresh_token';
  static const _userIdKey = 'auth_user_id';
  static const _companyIdKey = 'auth_company_id';
  static const _nameKey = 'auth_name';
  static const _emailKey = 'auth_email';
  static const _isManagerKey = 'auth_is_manager';

  Future<void> saveSession({
    required String token,
    required String refreshToken,
    required String userId,
    required String companyId,
    required String name,
    required String email,
    required bool isManager,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _refreshKey, value: refreshToken);
    await _storage.write(key: _userIdKey, value: userId);
    await _storage.write(key: _companyIdKey, value: companyId);
    await _storage.write(key: _nameKey, value: name);
    await _storage.write(key: _emailKey, value: email);
    await _storage.write(
      key: _isManagerKey,
      value: isManager ? 'true' : 'false',
    );
  }

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<String?> readRefreshToken() => _storage.read(key: _refreshKey);

  Future<String?> readUserId() => _storage.read(key: _userIdKey);

  Future<String?> readCompanyId() => _storage.read(key: _companyIdKey);

  Future<String?> readName() => _storage.read(key: _nameKey);

  Future<String?> readEmail() => _storage.read(key: _emailKey);

  Future<bool> readIsManager() async {
    return await _storage.read(key: _isManagerKey) == 'true';
  }

  Future<void> clear() => _storage.deleteAll();
}
