import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stopmate/repositories/auth_repository.dart';
import 'package:stopmate/services/api_client.dart';
import 'package:stopmate/services/local_storage_service.dart';
import 'package:stopmate/services/secure_storage_service.dart';

class MemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> saveToken(String token) async => _token = token;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> clearToken() async => _token = null;
}

void main() {
  late MemoryTokenStorage tokenStorage;
  late LocalStorageService localStorage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    localStorage = LocalStorageService(prefs);
    tokenStorage = MemoryTokenStorage();
  });

  test('register, restoreSession, logout, and unauthorized callback', () async {
    var unauthorizedTriggered = false;

    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/register') {
        return http.Response(
          jsonEncode({
            'access_token': 'jwt-token-123',
            'token_type': 'bearer',
            'user': {
              'id': 7,
              'name': 'Kiran Rao',
              'email': 'kiran@example.com',
              'created_at': '2026-11-26T08:00:00Z',
            },
          }),
          201,
        );
      }
      if (request.url.path == '/auth/me') {
        if (request.headers['Authorization'] == 'Bearer jwt-token-123') {
          return http.Response(
            jsonEncode({
              'id': 7,
              'name': 'Kiran Rao',
              'email': 'kiran@example.com',
              'created_at': '2026-11-26T08:00:00Z',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'detail': 'Unauthorized'}), 401);
      }
      if (request.url.path == '/auth/logout') {
        return http.Response(jsonEncode({'message': 'Signed out'}), 200);
      }
      return http.Response('{}', 404);
    });

    final api = ApiClient(
      baseUrl: 'http://localhost:8000',
      tokenProvider: tokenStorage.readToken,
      httpClient: mockClient,
      onUnauthorized: () async => unauthorizedTriggered = true,
    );

    final repo = AuthRepository(
      apiClient: api,
      tokenStorage: tokenStorage,
      localStorage: localStorage,
    );

    final reg = await repo.register(
      name: 'Kiran Rao',
      email: 'kiran@example.com',
      password: 'Password1',
    );
    expect(reg.user.email, 'kiran@example.com');
    expect(await tokenStorage.readToken(), 'jwt-token-123');

    // Session persistence restore succeeds
    final restored = await repo.restoreSession();
    expect(restored?.name, 'Kiran Rao');

    // Logout clears token and cached user
    await repo.logout();
    expect(await tokenStorage.readToken(), isNull);
    expect(await repo.restoreSession(), isNull);

    // Expired/tampered token triggers 401 unauthorized flow
    await tokenStorage.saveToken('expired-token');
    final failedRestore = await repo.restoreSession();
    expect(failedRestore, isNull);
    expect(unauthorizedTriggered, isTrue);
  });

  test('login surfaces backend error message on invalid credentials', () async {
    final mockClient = MockClient((_) async {
      return http.Response(
        jsonEncode({'detail': 'Invalid email or password.'}),
        401,
      );
    });

    final api = ApiClient(
      baseUrl: 'http://localhost:8000',
      tokenProvider: tokenStorage.readToken,
      httpClient: mockClient,
    );
    final repo = AuthRepository(
      apiClient: api,
      tokenStorage: tokenStorage,
      localStorage: localStorage,
    );

    await expectLater(
      () => repo.login(email: 'kiran@example.com', password: 'Wrong123'),
      throwsA(
        predicate<ApiException>(
          (e) => e.statusCode == 401 && e.message == 'Invalid email or password.',
        ),
      ),
    );
  });
}
