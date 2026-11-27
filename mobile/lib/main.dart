import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'services/local_storage_service.dart';
import 'services/location_service.dart';
import 'services/notification_service.dart';
import 'services/secure_storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final notificationService = LocalNotificationService();
  await notificationService.initialize();

  final deps = StopMateDependencies(
    apiBaseUrl: AppConfig.apiBaseUrl,
    localStorage: LocalStorageService(prefs),
    tokenStorage: SecureStorageService(),
    locationService: GeolocatorLocationService(),
    notificationGateway: notificationService,
  );

  runApp(StopMateApp(deps: deps));
}
