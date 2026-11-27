import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/stopmate_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/journey_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/places_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/search_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/destination_repository.dart';
import '../../repositories/journey_repository.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/shell/main_shell.dart';
import '../../services/api_client.dart';
import '../../services/geocoding_service.dart';
import '../../services/local_storage_service.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';
import '../../services/routing_service.dart';
import '../../services/secure_storage_service.dart';
import '../../widgets/stopmate_logo.dart';

class StopMateDependencies {
  StopMateDependencies({
    required this.apiBaseUrl,
    required this.localStorage,
    required this.tokenStorage,
    required this.locationService,
    required this.notificationGateway,
    GeocodingService? geocodingService,
    RoutingService? routingService,
  })  : geocodingService = geocodingService ?? GeocodingService(),
        routingService = routingService ?? RoutingService();

  final String apiBaseUrl;
  final LocalStorageService localStorage;
  final TokenStorage tokenStorage;
  final LocationService locationService;
  final NotificationGateway notificationGateway;
  final GeocodingService geocodingService;
  final RoutingService routingService;
}

class StopMateApp extends StatefulWidget {
  const StopMateApp({super.key, required this.deps});

  final StopMateDependencies deps;

  @override
  State<StopMateApp> createState() => _StopMateAppState();
}

class _StopMateAppState extends State<StopMateApp> {
  late final ApiClient _apiClient;
  late final AuthProvider _authProvider;
  late final LocationProvider _locationProvider;
  late final SearchProvider _searchProvider;
  late final PlacesProvider _placesProvider;
  late final PreferencesProvider _preferencesProvider;
  late final JourneyProvider _journeyProvider;

  @override
  void initState() {
    super.initState();

    _apiClient = ApiClient(
      baseUrl: widget.deps.apiBaseUrl,
      tokenProvider: widget.deps.tokenStorage.readToken,
      onUnauthorized: () async {
        await _authProvider.handleUnauthorized();
        await _journeyProvider.handleLogout();
        _placesProvider.clear();
      },
    );

    _authProvider = AuthProvider(
      AuthRepository(
        apiClient: _apiClient,
        tokenStorage: widget.deps.tokenStorage,
        localStorage: widget.deps.localStorage,
      ),
    );

    _locationProvider = LocationProvider(
      locationService: widget.deps.locationService,
      geocodingService: widget.deps.geocodingService,
    );

    _searchProvider = SearchProvider(
      geocodingService: widget.deps.geocodingService,
      localStorage: widget.deps.localStorage,
    );

    _placesProvider = PlacesProvider(DestinationRepository(_apiClient));

    _preferencesProvider = PreferencesProvider(
      localStorage: widget.deps.localStorage,
      notificationGateway: widget.deps.notificationGateway,
    );

    _journeyProvider = JourneyProvider(
      repository: JourneyRepository(
        apiClient: _apiClient,
        localStorage: widget.deps.localStorage,
      ),
      locationService: widget.deps.locationService,
      routingService: widget.deps.routingService,
      notificationGateway: widget.deps.notificationGateway,
    )
      ..syncPreferences(_preferencesProvider.preferences)
      ..onSampleReceived = _locationProvider.updateFromActiveSample;

    _preferencesProvider.addListener(_syncPrefsToJourney);
    _authProvider.initialize();
  }

  void _syncPrefsToJourney() {
    _journeyProvider.syncPreferences(_preferencesProvider.preferences);
  }

  @override
  void dispose() {
    _preferencesProvider.removeListener(_syncPrefsToJourney);
    _journeyProvider.dispose();
    _searchProvider.dispose();
    _preferencesProvider.dispose();
    _placesProvider.dispose();
    _locationProvider.dispose();
    _authProvider.dispose();
    _apiClient.dispose();
    widget.deps.geocodingService.dispose();
    widget.deps.routingService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authProvider),
        ChangeNotifierProvider.value(value: _locationProvider),
        ChangeNotifierProvider.value(value: _searchProvider),
        ChangeNotifierProvider.value(value: _placesProvider),
        ChangeNotifierProvider.value(value: _preferencesProvider),
        ChangeNotifierProvider.value(value: _journeyProvider),
      ],
      child: Consumer2<PreferencesProvider, AuthProvider>(
        builder: (context, prefs, auth, _) {
          return MaterialApp(
            title: 'StopMate',
            debugShowCheckedModeBanner: false,
            theme: StopMateTheme.light(),
            darkTheme: StopMateTheme.dark(),
            themeMode: prefs.preferences.themeMode,
            home: switch (auth.status) {
              AuthStatus.initializing => const _SplashGate(),
              AuthStatus.unauthenticated => const LoginScreen(),
              AuthStatus.authenticated => const MainShell(),
            },
          );
        },
      ),
    );
  }
}

class _SplashGate extends StatelessWidget {
  const _SplashGate();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StopMateLogo(size: 52, showWordmark: true),
            SizedBox(height: 18),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
          ],
        ),
      ),
    );
  }
}
