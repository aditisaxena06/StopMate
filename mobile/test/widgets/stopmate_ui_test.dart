import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stopmate/providers/auth_provider.dart';
import 'package:stopmate/repositories/auth_repository.dart';
import 'package:stopmate/screens/auth/forgot_password_screen.dart';
import 'package:stopmate/screens/auth/login_screen.dart';
import 'package:stopmate/services/api_client.dart';
import 'package:stopmate/services/local_storage_service.dart';
import 'package:stopmate/services/secure_storage_service.dart';

class _StubTokenStorage implements TokenStorage {
  @override
  Future<void> clearToken() async {}
  @override
  Future<String?> readToken() async => null;
  @override
  Future<void> saveToken(String token) async {}
}

void main() {
  late AuthProvider auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      baseUrl: 'http://localhost:8000',
      tokenProvider: () async => null,
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );
    auth = AuthProvider(
      AuthRepository(
        apiClient: api,
        tokenStorage: _StubTokenStorage(),
        localStorage: LocalStorageService(prefs),
      ),
    );
  });

  tearDown(() => auth.dispose());

  testWidgets('LoginScreen validates empty and invalid email inputs', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Email address is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('ForgotPasswordScreen clearly discloses local no-email limitation', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(home: ForgotPasswordScreen()),
      ),
    );

    expect(find.textContaining('outbound email delivery is not configured'), findsOneWidget);
  });
}
