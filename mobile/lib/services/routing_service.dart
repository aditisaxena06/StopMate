import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../core/config/app_config.dart';
import '../core/utils/geo_utils.dart';
import '../models/route_info.dart';

/// Fetches road route geometry and baseline duration from public OSRM,
/// falling back honestly to straight-line geodesic distance if unavailable.
class RoutingService {
  RoutingService({http.Client? httpClient})
      : _client = httpClient ?? http.Client();

  final http.Client _client;

  Future<RouteInfo> fetchRoute({
    required double originLat,
    required double originLon,
    required double destLat,
    required double destLon,
  }) async {
    final url = Uri.parse(
      '${AppConfig.osrmBaseUrl}/route/v1/driving/'
      '$originLon,$originLat;$destLon,$destLat'
      '?overview=full&geometries=geojson',
    );

    try {
      final response = await _client.get(
        url,
        headers: const {'User-Agent': AppConfig.osmUserAgent},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final routes = decoded['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final primary = routes.first as Map<String, dynamic>;
          final geometry = primary['geometry'] as Map<String, dynamic>;
          final coords = geometry['coordinates'] as List<dynamic>;
          final points = coords
              .map((c) {
                final pair = c as List<dynamic>;
                return LatLng(
                  (pair[1] as num).toDouble(),
                  (pair[0] as num).toDouble(),
                );
              })
              .toList();

          final distance = (primary['distance'] as num).toDouble();
          final duration = (primary['duration'] as num).toDouble();

          if (points.length >= 2) {
            return RouteInfo(
              polyline: points,
              distanceMeters: distance,
              durationSeconds: duration,
              isApproximateFallback: false,
            );
          }
        }
      }
    } catch (_) {
      // Fall through to honest geodesic approximation.
    }

    final straightMeters =
        GeoUtils.haversineMeters(originLat, originLon, destLat, destLon);
    // Conservative ~22 km/h (6.1 m/s) urban transit approximation when OSRM is unavailable.
    const approxUrbanSpeedMps = 6.1;
    return RouteInfo(
      polyline: [LatLng(originLat, originLon), LatLng(destLat, destLon)],
      distanceMeters: straightMeters,
      durationSeconds: straightMeters / approxUrbanSpeedMps,
      isApproximateFallback: true,
    );
  }

  void dispose() {
    _client.close();
  }
}
