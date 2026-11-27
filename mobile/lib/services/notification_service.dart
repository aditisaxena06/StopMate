import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/user_preferences.dart';
import 'eta_alert_engine.dart';

abstract class NotificationGateway {
  Future<void> initialize();
  Future<bool> requestPermission();
  Future<bool> areNotificationsEnabled();
  Future<void> showMilestoneAlert({
    required AlertMilestone milestone,
    required String destinationName,
    required UserPreferences preferences,
  });
}

/// Manages Android notification channels and high-priority wake-up alerts.
class LocalNotificationService implements NotificationGateway {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings: settings);

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        for (final sound in [true, false]) {
          for (final vib in [true, false]) {
            await androidImpl.createNotificationChannel(
              _buildChannel(sound: sound, vibration: vib),
            );
          }
        }
      }
    }

    _initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    }
    return true;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    await initialize();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await androidImpl?.areNotificationsEnabled() ?? true;
    }
    return true;
  }

  @override
  Future<void> showMilestoneAlert({
    required AlertMilestone milestone,
    required String destinationName,
    required UserPreferences preferences,
  }) async {
    await initialize();
    final channelId = _channelId(
      sound: preferences.soundEnabled,
      vibration: preferences.vibrationEnabled,
    );
    final channelName = _channelName(
      sound: preferences.soundEnabled,
      vibration: preferences.vibrationEnabled,
    );

    final isArrival = milestone == AlertMilestone.arrival;
    final pattern = Int64List.fromList(
      isArrival ? [0, 500, 200, 500, 200, 700] : [0, 350, 150, 350],
    );

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'Wake-up alerts before and at your transit stop.',
      importance: Importance.max,
      priority: Priority.max,
      playSound: preferences.soundEnabled,
      enableVibration: preferences.vibrationEnabled,
      vibrationPattern: preferences.vibrationEnabled ? pattern : null,
      category: isArrival
          ? AndroidNotificationCategory.alarm
          : AndroidNotificationCategory.navigation,
      visibility: NotificationVisibility.public,
      ticker: '${milestone.title} — $destinationName',
      styleInformation: BigTextStyleInformation(
        '${milestone.body}\nStop: $destinationName',
      ),
    );

    await _plugin.show(
      id: 2000 + milestone.index,
      title: '${milestone.title} • $destinationName',
      body: milestone.body,
      notificationDetails: NotificationDetails(android: androidDetails),
      payload: milestone.name,
    );
  }

  String _channelId({required bool sound, required bool vibration}) =>
      'stopmate_wake_${sound ? 's1' : 's0'}_${vibration ? 'v1' : 'v0'}';

  String _channelName({required bool sound, required bool vibration}) {
    if (sound && vibration) return 'Stop Alerts (Sound & Vibrate)';
    if (sound) return 'Stop Alerts (Sound Only)';
    if (vibration) return 'Stop Alerts (Vibrate Only)';
    return 'Stop Alerts (Silent)';
  }

  AndroidNotificationChannel _buildChannel({
    required bool sound,
    required bool vibration,
  }) {
    return AndroidNotificationChannel(
      _channelId(sound: sound, vibration: vibration),
      _channelName(sound: sound, vibration: vibration),
      description: 'Approaching stop and arrival alerts from StopMate.',
      importance: Importance.max,
      playSound: sound,
      enableVibration: vibration,
      audioAttributesUsage:
          sound ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
    );
  }
}
