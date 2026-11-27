import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/location_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/status_banner.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PreferencesProvider>().refreshNotificationStatus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefsProvider = context.watch<PreferencesProvider>();
    final prefs = prefsProvider.preferences;
    final location = context.watch<LocationProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'Alert preferences',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Notification sound'),
                  subtitle: const Text('Play alarm audio for stop alerts'),
                  value: prefs.soundEnabled,
                  onChanged: (v) => prefsProvider.updatePreferences(
                    prefs.copyWith(soundEnabled: v),
                  ),
                ),
                Divider(color: scheme.outline),
                SwitchListTile(
                  title: const Text('Vibration'),
                  subtitle: const Text('Vibrate when approaching or arriving'),
                  value: prefs.vibrationEnabled,
                  onChanged: (v) => prefsProvider.updatePreferences(
                    prefs.copyWith(vibrationEnabled: v),
                  ),
                ),
                Divider(color: scheme.outline),
                SwitchListTile(
                  title: const Text('10-minute alert'),
                  value: prefs.alert10MinEnabled,
                  onChanged: (v) => prefsProvider.updatePreferences(
                    prefs.copyWith(alert10MinEnabled: v),
                  ),
                ),
                Divider(color: scheme.outline),
                SwitchListTile(
                  title: const Text('5-minute alert'),
                  value: prefs.alert5MinEnabled,
                  onChanged: (v) => prefsProvider.updatePreferences(
                    prefs.copyWith(alert5MinEnabled: v),
                  ),
                ),
                Divider(color: scheme.outline),
                SwitchListTile(
                  title: const Text('2-minute alert'),
                  value: prefs.alert2MinEnabled,
                  onChanged: (v) => prefsProvider.updatePreferences(
                    prefs.copyWith(alert2MinEnabled: v),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Text(
            'Appearance',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('System'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Day'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Night'),
                  ),
                ],
                selected: {prefs.themeMode},
                onSelectionChanged: (set) {
                  if (set.isNotEmpty) {
                    prefsProvider.setThemeMode(set.first);
                  }
                },
              ),
            ),
          ),

          const SizedBox(height: 20),
          Text(
            'Permissions & background reliability',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          if (!prefsProvider.notificationsEnabled) ...[
            StatusBanner(
              tone: BannerTone.warning,
              message: 'Notifications are disabled. Wake-up alerts cannot appear.',
              actionLabel: 'Allow',
              onAction: prefsProvider.requestNotificationPermission,
            ),
            const SizedBox(height: 10),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        location.accessStatus == LocationAccessStatus.granted
                            ? Icons.check_circle_outline_rounded
                            : Icons.location_off_outlined,
                        color: location.accessStatus == LocationAccessStatus.granted
                            ? scheme.secondary
                            : scheme.error,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          location.accessStatus == LocationAccessStatus.granted
                              ? 'Location permission granted'
                              : 'Location permission needed',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: location.openAppSettings,
                        child: const Text('App settings'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'StopMate uses an Android foreground location service with a persistent notification only while a journey is active. Some device makers (Xiaomi, Oppo, Vivo, Realme, OnePlus, Samsung) apply aggressive battery savers that can pause background GPS when the screen is off. Disable battery restriction for StopMate in Android App Settings for best reliability.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          Text(
            'Privacy',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'StopMate does not collect continuous background location outside an active journey. Only your account details, saved stops, and journey start/end summaries are stored on the server.',
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
