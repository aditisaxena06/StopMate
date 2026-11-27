import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stopmate/services/geocoding_service.dart';
import 'package:stopmate/services/routing_service.dart';

void main() {
  group('GeocodingService', () {
    test('parses valid Nominatim results', () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['q'], 'Ameerpet Metro');
        expect(request.headers['User-Agent'], contains('StopMate'));
        return http.Response(
          jsonEncode([
            {
              'name': 'Ameerpet Metro Station',
              'display_name': 'Ameerpet Metro Station, Ameerpet, Hyderabad, Telangana',
              'lat': '17.4375',
              'lon': '78.4483',
              'type': 'station',
            }
          ]),
          200,
        );
      });

      final service = GeocodingService(httpClient: client);
      final results = await service.searchPlaces('Ameerpet Metro');
      expect(results, hasLength(1));
      expect(results.first.name, 'Ameerpet Metro Station');
      expect(results.first.latitude, closeTo(17.4375, 0.0001));
    });

    test('handles empty query, short query, empty list, rate limit, and network errors', () async {
      final emptyClient = MockClient((_) async => http.Response('[]', 200));
      final emptySvc = GeocodingService(httpClient: emptyClient);

      expect(await emptySvc.searchPlaces('   '), isEmpty);
      await expectLater(
        () => emptySvc.searchPlaces('a'),
        throwsA(isA<GeocodingException>()),
      );
      expect(await emptySvc.searchPlaces('UnknownPlaceXYZ'), isEmpty);

      final rateLimitedSvc = GeocodingService(
        httpClient: MockClient((_) async => http.Response('Too Many', 429)),
      );
      await expectLater(
        () => rateLimitedSvc.searchPlaces('Madhapur'),
        throwsA(isA<GeocodingException>()),
      );

      final offlineSvc = GeocodingService(
        httpClient: MockClient((_) async => throw const SocketException('offline')),
      );
      await expectLater(
        () => offlineSvc.searchPlaces('Madhapur'),
        throwsA(isA<GeocodingException>()),
      );
    });
  });

  group('RoutingService', () {
    test('decodes OSRM polyline and falls back honestly when OSRM fails', () async {
      final okClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'routes': [
              {
                'distance': 11500.0,
                'duration': 1500.0,
                'geometry': {
                  'coordinates': [
                    [78.3614, 17.4967],
                    [78.4000, 17.4600],
                    [78.4483, 17.4375],
                  ],
                },
              }
            ],
          }),
          200,
        );
      });

      final okRoute = await RoutingService(httpClient: okClient).fetchRoute(
        originLat: 17.4967,
        originLon: 78.3614,
        destLat: 17.4375,
        destLon: 78.4483,
      );
      expect(okRoute.isApproximateFallback, isFalse);
      expect(okRoute.polyline, hasLength(3));
      expect(okRoute.distanceMeters, 11500.0);

      final failClient = MockClient((_) async => http.Response('error', 503));
      final fallbackRoute = await RoutingService(httpClient: failClient).fetchRoute(
        originLat: 17.4967,
        originLon: 78.3614,
        destLat: 17.4375,
        destLon: 78.4483,
      );
      expect(fallbackRoute.isApproximateFallback, isTrue);
      expect(fallbackRoute.polyline, hasLength(2));
      expect(fallbackRoute.distanceMeters, greaterThan(9000));
    });
  });
}
