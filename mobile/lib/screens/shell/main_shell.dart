import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/journey_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/places_provider.dart';
import '../history/journey_history_screen.dart';
import '../home/home_screen.dart';
import '../journey/active_journey_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/settings_screen.dart';
import '../saved/saved_places_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PlacesProvider>().loadPlaces();
      context.read<JourneyProvider>().restoreOngoingJourney();
      context.read<LocationProvider>().refreshStatusAndLocation();
    });
  }

  @override
  Widget build(BuildContext context) {
    final journey = context.watch<JourneyProvider>();
    final hasOngoing = journey.hasOngoingJourney;

    final tabs = <({NavigationDestination dest, Widget screen})>[
      (
        dest: const NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Home',
        ),
        screen: HomeScreen(
          onOpenJourneyTab: () {
            setState(() => _tabIndex = 1);
          },
          onOpenProfileTab: () {
            setState(() => _tabIndex = hasOngoing ? 4 : 3);
          },
          onOpenSettings: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            );
          },
        ),
      ),
      if (hasOngoing)
        (
          dest: const NavigationDestination(
            icon: Icon(Icons.directions_transit_outlined),
            selectedIcon: Icon(Icons.directions_transit_rounded),
            label: 'Journey',
          ),
          screen: ActiveJourneyScreen(
            onGoHome: () => setState(() => _tabIndex = 0),
          ),
        ),
      (
        dest: const NavigationDestination(
          icon: Icon(Icons.bookmark_outline_rounded),
          selectedIcon: Icon(Icons.bookmark_rounded),
          label: 'Saved',
        ),
        screen: SavedPlacesScreen(
          onJourneyStarted: () {
            setState(() => _tabIndex = 1);
          },
        ),
      ),
      (
        dest: const NavigationDestination(
          icon: Icon(Icons.history_rounded),
          selectedIcon: Icon(Icons.history_rounded),
          label: 'History',
        ),
        screen: const JourneyHistoryScreen(),
      ),
      (
        dest: const NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profile',
        ),
        screen: const ProfileScreen(),
      ),
    ];

    final safeIndex = _tabIndex.clamp(0, tabs.length - 1);

    return Scaffold(
      body: IndexedStack(
        index: safeIndex,
        children: tabs.map((t) => t.screen).toList(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: tabs.map((t) => t.dest).toList(),
      ),
    );
  }
}
