import 'package:material_ui/material_ui.dart';

import '../models/user_preferences.dart';
import '../services/local_storage_service.dart';
import '../services/notification_service.dart';

class PreferencesProvider extends ChangeNotifier {
  PreferencesProvider({
    required this._localStorage,
    required NotificationGateway notificationGateway,
  }) : _notifications = notificationGateway {
    _preferences = _localStorage.loadPreferences();
  }

  final LocalStorageService _localStorage;
  final NotificationGateway _notifications;

  late UserPreferences _preferences;
  bool _notificationsEnabled = true;

  UserPreferences get preferences => _preferences;
  bool get notificationsEnabled => _notificationsEnabled;

  Future<void> refreshNotificationStatus() async {
    _notificationsEnabled = await _notifications.areNotificationsEnabled();
    notifyListeners();
  }

  Future<bool> requestNotificationPermission() async {
    final granted = await _notifications.requestPermission();
    _notificationsEnabled = granted;
    notifyListeners();
    return granted;
  }

  Future<void> updatePreferences(UserPreferences next) async {
    _preferences = next;
    await _localStorage.savePreferences(next);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      updatePreferences(_preferences.copyWith(themeMode: mode));
}
