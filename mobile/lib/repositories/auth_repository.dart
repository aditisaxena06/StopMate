import '../models/user.dart';
import '../services/api_client.dart';
import '../services/local_storage_service.dart';
import '../services/secure_storage_service.dart';

class AuthResult {
  const AuthResult({required this.user, required this.token});
  final User user;
  final String token;
}

class AuthRepository {
  AuthRepository({
    required ApiClient apiClient,
    required this._tokenStorage,
    required this._localStorage,
  }) : _api = apiClient;

  final ApiClient _api;
  final TokenStorage _tokenStorage;
  final LocalStorageService _localStorage;

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _api.postJson(
      '/auth/register',
      authenticated: false,
      body: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
    return _persistAuth(data);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.postJson(
      '/auth/login',
      authenticated: false,
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
    return _persistAuth(data);
  }

  Future<User?> restoreSession() async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      return null;
    }
    try {
      final data = await _api.getJson('/auth/me');
      final user = User.fromJson(data);
      await _localStorage.saveCachedUser(user);
      return user;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await clearLocalSession();
        return null;
      }
      // If server is temporarily unreachable, allow cached user until network recovers.
      return _localStorage.loadCachedUser();
    }
  }

  Future<User> updateProfile({required String name}) async {
    final data = await _api.patchJson(
      '/auth/me',
      body: {'name': name.trim()},
    );
    final user = User.fromJson(data);
    await _localStorage.saveCachedUser(user);
    return user;
  }

  Future<Map<String, dynamic>> requestPasswordResetInfo({
    required String email,
  }) async {
    return _api.postJson(
      '/auth/forgot-password',
      authenticated: false,
      body: {'email': email.trim().toLowerCase()},
    );
  }

  Future<void> resetPasswordWithToken({
    required String token,
    required String newPassword,
  }) async {
    await _api.postJson(
      '/auth/reset-password',
      authenticated: false,
      body: {
        'token': token.trim(),
        'new_password': newPassword,
      },
    );
  }

  Future<void> logout() async {
    try {
      await _api.postJson('/auth/logout');
    } catch (_) {
      // Always clear local credentials even if offline.
    }
    await clearLocalSession();
  }

  Future<void> deleteAccount({required String password}) async {
    await _api.deleteJson(
      '/auth/account',
      body: {'password': password},
    );
    await clearLocalSession();
  }

  Future<void> clearLocalSession() async {
    await _tokenStorage.clearToken();
    await _localStorage.clearUserSessionData();
  }

  Future<AuthResult> _persistAuth(Map<String, dynamic> data) async {
    final token = data['access_token'] as String;
    final user = User.fromJson(data['user'] as Map<String, dynamic>);
    await _tokenStorage.saveToken(token);
    await _localStorage.saveCachedUser(user);
    return AuthResult(user: user, token: token);
  }
}
