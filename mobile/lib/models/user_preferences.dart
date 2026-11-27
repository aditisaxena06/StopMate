import 'package:material_ui/material_ui.dart';

class UserPreferences {
  const UserPreferences({
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.alert10MinEnabled = true,
    this.alert5MinEnabled = true,
    this.alert2MinEnabled = true,
    this.themeMode = ThemeMode.system,
  });

  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool alert10MinEnabled;
  final bool alert5MinEnabled;
  final bool alert2MinEnabled;
  final ThemeMode themeMode;

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    final modeStr = json['theme_mode'] as String? ?? 'system';
    final mode = ThemeMode.values.firstWhere(
      (m) => m.name == modeStr,
      orElse: () => ThemeMode.system,
    );
    return UserPreferences(
      soundEnabled: (json['sound_enabled'] as bool?) ?? true,
      vibrationEnabled: (json['vibration_enabled'] as bool?) ?? true,
      alert10MinEnabled: (json['alert_10_min_enabled'] as bool?) ?? true,
      alert5MinEnabled: (json['alert_5_min_enabled'] as bool?) ?? true,
      alert2MinEnabled: (json['alert_2_min_enabled'] as bool?) ?? true,
      themeMode: mode,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sound_enabled': soundEnabled,
      'vibration_enabled': vibrationEnabled,
      'alert_10_min_enabled': alert10MinEnabled,
      'alert_5_min_enabled': alert5MinEnabled,
      'alert_2_min_enabled': alert2MinEnabled,
      'theme_mode': themeMode.name,
    };
  }

  UserPreferences copyWith({
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? alert10MinEnabled,
    bool? alert5MinEnabled,
    bool? alert2MinEnabled,
    ThemeMode? themeMode,
  }) {
    return UserPreferences(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      alert10MinEnabled: alert10MinEnabled ?? this.alert10MinEnabled,
      alert5MinEnabled: alert5MinEnabled ?? this.alert5MinEnabled,
      alert2MinEnabled: alert2MinEnabled ?? this.alert2MinEnabled,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}
