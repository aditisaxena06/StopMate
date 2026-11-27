import 'package:latlong2/latlong.dart';

/// Route geometry and baseline road distance/duration from OSRM or geodesic fallback.
class RouteInfo {
  const RouteInfo({
    required this.polyline,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.isApproximateFallback,
  });

  final List<LatLng> polyline;
  final double distanceMeters;
  final double durationSeconds;

  /// True when OSRM routing could not be fetched and straight-line approximation is used.
  final bool isApproximateFallback;
}
