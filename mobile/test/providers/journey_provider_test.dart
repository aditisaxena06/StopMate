import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stopmate/models/journey.dart';
import 'package:stopmate/models/place_result.dart';
import 'package:stopmate/models/user_preferences.dart';
import 'package:stopmate/providers/journey_provider.dart';
import 'package:stopmate/repositories/journey_repository.dart';
import 'package:stopmate/services/api_client.dart';
import 'package:stopmate/services/eta_alert_engine.dart';
import 'package:stopmate/services/local_storage_service.dart';
import 'package:stopmate/services/location_service.dart';
import 'package:stopmate/services/notification_service.dart';
import 'package:stopmate/services/routing_service.dart';

class FakeLocationService implements LocationService {
  LocationAccessStatus status = LocationAccessStatus.granted;
  final StreamController<GpsSample> controller = StreamController<GpsSample>.broadcast();
  bool trackingActive = false;

  @override
  Future<LocationAccessStatus> checkStatus() async => status;

  @override
  Future<LocationAccessStatus> requestPermission() async => status;

  @override
  Future<GpsSample?> getCurrentSample() async => null;

  @override
  Stream<GpsSample> startForegroundTracking({required String destinationName}) {
    trackingActive = true;
    return controller.stream;
  }

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

class FakeNotificationGateway implements NotificationGateway {
  final List<(AlertMilestone, String)> sentAlerts = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<void> showMilestoneAlert({
    required AlertMilestone milestone,
    required String destinationName,
    required UserPreferences preferences,
  }) async {
    sentAlerts.add((milestone, destinationName));
  }
}

void main() {
  late FakeLocationService fakeLocation;
  late FakeNotificationGateway fakeNotifications;
  late LocalStorageService localStorage;
  late JourneyProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    localStorage = LocalStorageService(prefs);
    fakeLocation = FakeLocationService();
    fakeNotifications = FakeNotificationGateway();

    var storedJourney = <String, dynamic>{};

    final apiClient = ApiClient(
      baseUrl: 'http://localhost:8000',
      tokenProvider: () async => 'token',
      httpClient: MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/journeys') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          storedJourney = {
            'id': 42,
            ...body,
            'status': 'active',
            'started_at': '2026-11-26T08:00:00Z',
            'ended_at': null,
            'alert_10_sent': false,
            'alert_5_sent': false,
            'alert_2_sent': false,
            'arrival_sent': false,
          };
          return http.Response(jsonEncode(storedJourney), 201);
        }
        if (request.method == 'PATCH' && request.url.path == '/journeys/42') {
          final patch = jsonDecode(request.body) as Map<String, dynamic>;
          storedJourney = {...storedJourney, ...patch};
          return http.Response(jsonEncode(storedJourney), 200);
        }
        if (request.method == 'GET' && request.url.path == '/journeys/active') {
          return http.Response(
            jsonEncode({'journey': storedJourney.isEmpty ? null : storedJourney}),
            200,
          );
        }
        if (request.method == 'GET' && request.url.path == '/journeys') {
          return http.Response(
            jsonEncode(storedJourney.isEmpty ? [] : [storedJourney]),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );

    final routingClient = MockClient((_) async => http.Response('err', 503));

    provider = JourneyProvider(
      repository: JourneyRepository(
        apiClient: apiClient,
        localStorage: localStorage,
      ),
      locationService: fakeLocation,
      routingService: RoutingService(httpClient: routingClient),
      notificationGateway: fakeNotifications,
    );
  });

  tearDown(() async {
    await fakeLocation.controller.close();
    provider.dispose();
  });

  test('journey start, duplicate prevention, pause, resume, GPS error recovery, alerts, and end', () async {
    const dest = PlaceResult(
      name: 'Secunderabad Station',
      displayAddress: 'Secunderabad, Hyderabad',
      latitude: 17.4399,
      longitude: 78.4983,
    );
    final origin = GpsSample(
      latitude: 17.4399,
      longitude: 78.4100,
      accuracyMeters: 10,
      speedMetersPerSecond: 10,
      timestamp: DateTime.utc(2026, 11, 26, 8, 0),
    );

    final started = await provider.startJourney(
      destination: dest,
      originSample: origin,
      originName: 'Panjagutta',
    );
    expect(started, isTrue);
    expect(provider.hasOngoingJourney, isTrue);

    // Duplicate start rejected
    final dup = await provider.startJourney(
      destination: dest,
      originSample: origin,
      originName: 'Panjagutta',
    );
    expect(dup, isFalse);
    expect(provider.error, contains('already in progress'));

    // Pause & Resume
    await provider.pauseJourney();
    expect(provider.activeJourney?.status, JourneyStatus.paused);
    await provider.resumeJourney();
    expect(provider.activeJourney?.status, JourneyStatus.active);

    // Simulate temporary GPS error then recovery + milestone alert
    fakeLocation.controller.addError(Exception('GPS lost'));
    await Future<void>.delayed(Duration.zero);
    expect(provider.gpsWarning, isNotNull);

    // Speed warm-up sample then 5-min zone sample
    await provider.processGpsSampleForTest(
      GpsSample(
        latitude: 17.4399,
        longitude: 78.4650,
        accuracyMeters: 10,
        speedMetersPerSecond: 10,
        timestamp: DateTime.utc(2026, 11, 26, 8, 4),
      ),
    );
    await provider.processGpsSampleForTest(
      GpsSample(
        latitude: 17.4399,
        longitude: 78.4720,
        accuracyMeters: 10,
        speedMetersPerSecond: 10,
        timestamp: DateTime.utc(2026, 11, 26, 8, 6),
      ),
    );

    expect(fakeNotifications.sentAlerts, isNotEmpty);

    await provider.endJourney(markCompleted: true);
    expect(provider.hasOngoingJourney, isFalse);
    expect(provider.history, hasLength(1));
  });

  test('restores persisted active journey on app restart', () async {
    final saved = Journey(
      id: 42,
      originName: 'LB Nagar',
      originLat: 17.3457,
      originLon: 78.5522,
      destinationName: 'Koti',
      destinationAddress: 'Koti, Hyderabad',
      destinationLat: 17.3850,
      destinationLon: 78.4867,
      status: JourneyStatus.active,
      startedAt: DateTime.utc(2026, 11, 26, 8, 0),
      alert10Sent: true,
    );
    await localStorage.saveActiveJourney(saved);

    await provider.restoreOngoingJourney();
    expect(provider.hasOngoingJourney, isTrue);
    expect(provider.activeJourney?.alert10Sent, isTrue);
    expect(fakeLocation.trackingActive, isTrue);
  });
}
