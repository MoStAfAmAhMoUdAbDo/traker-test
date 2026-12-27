import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../core/network/api_config.dart';
import '../../core/network/json_read.dart';
import '../../core/storage/secure_session_store.dart';
import 'auth_api.dart';
import 'auth_session.dart';
import 'profile_api.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    AuthApi? api,
    ProfileApi? profileApi,
    SecureSessionStore? store,
  }) : _api = api ?? AuthApi(),
       _profileApi = profileApi ?? ProfileApi(),
       _store = store ?? SecureSessionStore();

  static final AuthController instance = AuthController();

  final AuthApi _api;
  final ProfileApi _profileApi;
  final SecureSessionStore _store;

  AuthSession? _session;
  EmployeeProfile? _profile;
  bool _ready = false;
  bool _busy = false;
  String? _error;

  AuthSession? get session => _session;
  EmployeeProfile? get profile => _profile;
  bool get isReady => _ready;
  bool get isBusy => _busy;
  bool get isLoggedIn => _session != null;
  bool get isManager => _session?.isManager == true;
  String? get error => _error;

  String get displayName {
    final profileName = _profile?.name.trim() ?? '';
    if (profileName.isNotEmpty) {
      return profileName;
    }
    final sessionName = _session?.name.trim() ?? '';
    if (sessionName.isNotEmpty) {
      return sessionName;
    }
    return 'there';
  }

  String get displayEmail {
    final profileEmail = _profile?.email.trim() ?? '';
    if (profileEmail.isNotEmpty) {
      return profileEmail;
    }
    return _session?.email.trim() ?? '';
  }

  Future<void> restore() async {
    final token = await _store.readToken();
    final userId = await _store.readUserId();
    if (token != null &&
        token.isNotEmpty &&
        userId != null &&
        userId.isNotEmpty) {
      final session = AuthSession(
        token: token,
        refreshToken: await _store.readRefreshToken() ?? '',
        userId: userId,
        companyId: ApiConfig.companyId,
        name: await _store.readName() ?? '',
        email: await _store.readEmail() ?? '',
        isManager: await _store.readIsManager(),
      );
      _session = session;
      await _store.saveSession(
        token: session.token,
        refreshToken: session.refreshToken,
        userId: session.userId,
        companyId: ApiConfig.companyId,
        name: session.name,
        email: session.email,
        isManager: session.isManager,
      );
      await _loadProfile();
    }
    _ready = true;
    notifyListeners();
  }

  Future<bool> login({
    required String companyName,
    required String username,
    required String password,
  }) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final session = await _api.login(
        companyName: companyName.trim(),
        username: username.trim(),
        password: password,
      );
      await _store.saveSession(
        token: session.token,
        refreshToken: session.refreshToken,
        userId: session.userId,
        companyId: session.companyId,
        name: session.name,
        email: session.email,
        isManager: session.isManager,
      );
      _session = session;
      await _loadProfile();
      return true;
    } on AuthException catch (error) {
      _error = error.message;
      return false;
    } on DioException catch (error) {
      final body = asStringKeyMap(error.response?.data);
      final message = readJson(body, 'Message', 'message')?.toString().trim();
      if (message != null && message.isNotEmpty) {
        _error = message;
      } else if (error.response?.statusCode == 401) {
        _error = 'Invalid company, username, or password.';
      } else {
        _error = 'Unable to sign in. Check your connection and try again.';
      }
      return false;
    } catch (_) {
      _error = 'Unable to sign in. Check your connection and try again.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final current = _session;
    if (current != null) {
      try {
        await _api.logout(token: current.token);
      } catch (_) {
        // Local session is cleared even if the server logout call fails.
      }
    }
    await _store.clear();
    _session = null;
    _profile = null;
    notifyListeners();
  }

  Future<void> _loadProfile() async {
    final current = _session;
    if (current == null) {
      return;
    }
    try {
      _profile = await _profileApi.fetch(
        token: current.token,
        companyId: current.companyId,
      );
    } catch (_) {
      _profile = null;
    }
  }
}
