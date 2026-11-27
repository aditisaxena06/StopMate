import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Pure geographical math helpers for StopMate.
class GeoUtils {
  const GeoUtils._();

  static const double _earthRadiusMeters = 6371000.0;

  /// Great-circle distance between two coordinates in meters using the Haversine formula.
  static double haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final rLat1 = _toRadians(lat1);
    final rLat2 = _toRadians(lat2);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) *
            math.cos(rLat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  /// Calculates remaining distance along a polyline starting from the nearest vertex
  /// to the current position, plus the distance from current position to that vertex.
  ///
  /// Falls back to direct Haversine distance if the polyline is empty or too far off-route.
  static double remainingDistanceAlongRoute({
    required double currentLat,
    required double currentLon,
    required double destLat,
    required double destLon,
    required List<LatLng> routePoints,
  }) {
    final direct = haversineMeters(currentLat, currentLon, destLat, destLon);
    if (routePoints.length < 2) {
      return direct;
    }

    int closestIndex = 0;
    double closestDist = double.infinity;
    for (int i = 0; i < routePoints.length; i++) {
      final p = routePoints[i];
      final d = haversineMeters(currentLat, currentLon, p.latitude, p.longitude);
      if (d < closestDist) {
        closestDist = d;
        closestIndex = i;
      }
    }

    // If user is more than 1.5 km off the polyline, direct distance is more honest.
    if (closestDist > 1500) {
      return direct;
    }

    double remaining = closestDist;
    for (int i = closestIndex; i < routePoints.length - 1; i++) {
      final a = routePoints[i];
      final b = routePoints[i + 1];
      remaining += haversineMeters(a.latitude, a.longitude, b.latitude, b.longitude);
    }

    return math.max(remaining, direct * 0.9);
  }

  static double _toRadians(double deg) => deg * (math.pi / 180.0);
}
