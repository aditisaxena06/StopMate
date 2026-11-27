import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../models/place_result.dart';

class GeocodingException implements Exception {
  const GeocodingException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Free OpenStreetMap Nominatim geocoding client with rate-limit compliance
/// (1 request/sec throttle and identifying User-Agent header).
class GeocodingService {
  GeocodingService({http.Client? httpClient})
      : _client = httpClient ?? http.Client();

  final http.Client _client;
  DateTime? _lastRequestAt;

  Future<List<PlaceResult>> searchPlaces(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      return const [];
    }
    if (query.length < 2) {
      throw const GeocodingException('Enter at least 2 characters to search.');
    }

    await _respectRateLimit();

    // Bias towards Greater Hyderabad (without bounding strictly so all Indian cities work).
    final uri = Uri.parse('${AppConfig.nominatimBaseUrl}/search').replace(
      queryParameters: {
        'q': query,
        'format': 'jsonv2',
        'addressdetails': '1',
        'limit': '8',
        'countrycodes': 'in',
        'viewbox': '78.15,17.65,78.75,17.15',
        'bounded': '0',
      },
    );

    try {
      final response = await _client.get(
        uri,
        headers: const {
          'User-Agent': AppConfig.osmUserAgent,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 429) {
        throw const GeocodingException(
          'Search service is busy. Please wait a second and try again.',
        );
      }
      if (response.statusCode != 200) {
        throw GeocodingException(
          'Location search failed (HTTP ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List<dynamic>) {
        throw const GeocodingException('Unexpected response from search service.');
      }

      return decoded
          .whereType<Map<String, dynamic>>()
          .map(PlaceResult.fromNominatim)
          .toList();
    } on GeocodingException {
      rethrow;
    } on SocketException {
      throw const GeocodingException(
        'No internet connection. Unable to search places right now.',
      );
    } on TimeoutException {
      throw const GeocodingException(
        'Location search timed out. Please try again.',
      );
    } catch (_) {
      throw const GeocodingException('Could not complete location search.');
    }
  }

  Future<PlaceResult> reverseGeocode(double lat, double lon) async {
    await _respectRateLimit();

    final uri = Uri.parse('${AppConfig.nominatimBaseUrl}/reverse').replace(
      queryParameters: {
        'lat': lat.toStringAsFixed(6),
        'lon': lon.toStringAsFixed(6),
        'format': 'jsonv2',
      },
    );

    try {
      final response = await _client.get(
        uri,
        headers: const {
          'User-Agent': AppConfig.osmUserAgent,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        return PlaceResult(
          name: 'Pinned stop',
          displayAddress: '${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}',
          latitude: lat,
          longitude: lon,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded.containsKey('display_name')) {
        return PlaceResult.fromNominatim(decoded);
      }
    } catch (_) {
      // Honest coordinate fallback when reverse geocoding is unavailable.
    }

    return PlaceResult(
      name: 'Pinned stop',
      displayAddress: '${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}',
      latitude: lat,
      longitude: lon,
    );
  }

  Future<void> _respectRateLimit() async {
    final last = _lastRequestAt;
    if (last != null) {
      final elapsed = DateTime.now().difference(last);
      const minInterval = Duration(milliseconds: 1050);
      if (elapsed < minInterval) {
        await Future<void>.delayed(minInterval - elapsed);
      }
    }
    _lastRequestAt = DateTime.now();
  }

  void dispose() {
    _client.close();
  }
}
