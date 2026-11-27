import 'package:flutter/foundation.dart';

import '../models/user.dart';
import '../repositories/auth_repository.dart';
import '../services/api_client.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  authenticated,
}

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repository);

  final AuthRepository _repository;

  AuthStatus _status = AuthStatus.initializing;
  User? _user;
  bool _busy = false;
  String? _error;

  AuthStatus get status => _status;
  User? get user => _user;
  bool get busy => _busy;
  String? get error => _error;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _user != null;

  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }

  Future<void> initialize() async {
    _status = AuthStatus.initializing;
    notifyListeners();
    try {
      final restored = await _repository.restoreSession();
      _user = restored;
      _status = restored != null
          ? AuthStatus.authenticated
          : AuthStatus.unauthenticated;
    } catch (_) {
      _user = null;
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _repository.login(email: email, password: password);
      _user = result.user;
      _status = AuthStatus.authenticated;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Unable to sign in right now. Please try again.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _repository.register(
        name: name,
        email: email,
        password: password,
      );
      _user = result.user;
      _status = AuthStatus.authenticated;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Unable to create account right now. Please try again.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfileName(String name) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _user = await _repository.updateProfile(name: name);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Failed to update profile.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> requestPasswordResetInfo(String email) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      return await _repository.requestPasswordResetInfo(email: email);
    } on ApiException catch (e) {
      _error = e.message;
      return null;
    } catch (_) {
      _error = 'Unable to contact server for password reset.';
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> resetPasswordWithToken({
    required String token,
    required String newPassword,
  }) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.resetPasswordWithToken(
        token: token,
        newPassword: newPassword,
      );
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Failed to reset password.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _busy = true;
    notifyListeners();
    await _repository.logout();
    _user = null;
    _status = AuthStatus.unauthenticated;
    _error = null;
    _busy = false;
    notifyListeners();
  }

  Future<bool> deleteAccount(String password) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.deleteAccount(password: password);
      _user = null;
      _status = AuthStatus.unauthenticated;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Could not delete account right now.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> handleUnauthorized() async {
    await _repository.clearLocalSession();
    _user = null;
    _status = AuthStatus.unauthenticated;
    _error = 'Your session expired. Please sign in again.';
    notifyListeners();
  }
}
