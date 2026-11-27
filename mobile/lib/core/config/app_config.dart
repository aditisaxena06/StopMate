/// Runtime configuration for StopMate mobile client.
class AppConfig {
  const AppConfig._();

  /// Base URL of the StopMate FastAPI backend.
  /// Defaults to Android emulator host loopback (10.0.2.2:8000).
  /// Override at build/run time with:
  /// `--dart-define=STOPMATE_API_URL=https://your-backend.example`
  static const String apiBaseUrl = String.fromEnvironment(
    'STOPMATE_API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// OpenStreetMap Nominatim endpoint (free, requires identifying User-Agent).
  static const String nominatimBaseUrl = 'https://nominatim.openstreetmap.org';

  /// Public OSRM routing endpoint (free demo server, best-effort).
  static const String osrmBaseUrl = 'https://router.project-osrm.org';

  /// Identifying User-Agent header required by Nominatim & OSM usage policies.
  static const String osmUserAgent = 'StopMate/1.0 (https://stopmate.local; android-commuter-app)';

  /// Hyderabad city center fallback coordinates for initial map framing when GPS isn't ready yet.
  static const double defaultLatitude = 17.3850;
  static const double defaultLongitude = 78.4867;

  /// Arrival detection radius in meters.
  static const double arrivalRadiusMeters = 180.0;

  /// Number of consecutive valid GPS fixes within arrival radius required to confirm arrival.
  static const int requiredArrivalConfirmations = 2;

  /// Maximum acceptable GPS horizontal accuracy in meters for arrival/ETA confidence.
  static const double maxReliableAccuracyMeters = 80.0;
}
