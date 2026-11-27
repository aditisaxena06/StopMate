import '../models/journey.dart';
import '../services/api_client.dart';
import '../services/local_storage_service.dart';

class JourneyRepository {
  JourneyRepository({
    required ApiClient apiClient,
    required this._localStorage,
  }) : _api = apiClient;

  final ApiClient _api;
  final LocalStorageService _localStorage;

  Journey? loadLocalActiveJourney() => _localStorage.loadActiveJourney();

  Future<void> persistLocalActiveJourney(Journey? journey) =>
      _localStorage.saveActiveJourney(journey);

  Future<Journey?> fetchActiveJourney() async {
    try {
      final data = await _api.getJson('/journeys/active');
      if (data['journey'] == null) {
        return _localStorage.loadActiveJourney();
      }
      final journey = Journey.fromJson(data['journey'] as Map<String, dynamic>);
      await _localStorage.saveActiveJourney(journey);
      return journey;
    } catch (_) {
      return _localStorage.loadActiveJourney();
    }
  }

  Future<Journey> startJourney({
    required String originName,
    required double originLat,
    required double originLon,
    required String destinationName,
    required String destinationAddress,
    required double destinationLat,
    required double destinationLon,
    double? initialDistanceMeters,
  }) async {
    final data = await _api.postJson(
      '/journeys',
      body: {
        'origin_name': originName,
        'origin_lat': originLat,
        'origin_lon': originLon,
        'destination_name': destinationName,
        'destination_address': destinationAddress,
        'destination_lat': destinationLat,
        'destination_lon': destinationLon,
        'initial_distance_meters': initialDistanceMeters,
      },
    );
    final journey = Journey.fromJson(data);
    await _localStorage.saveActiveJourney(journey);
    return journey;
  }

  Future<Journey> syncJourneyState(Journey journey) async {
    await _localStorage.saveActiveJourney(
      journey.isOngoing ? journey : null,
    );
    try {
      final data = await _api.patchJson(
        '/journeys/${journey.id}',
        body: {
          'status': journey.status.name,
          'alert_10_sent': journey.alert10Sent,
          'alert_5_sent': journey.alert5Sent,
          'alert_2_sent': journey.alert2Sent,
          'arrival_sent': journey.arrivalSent,
        },
      );
      final updated = Journey.fromJson(data);
      await _localStorage.saveActiveJourney(
        updated.isOngoing ? updated : null,
      );
      return updated;
    } catch (_) {
      // Keep local snapshot intact so offline/poor-signal journeys continue safely.
      return journey;
    }
  }

  Future<List<Journey>> fetchHistory() async {
    final list = await _api.getJsonList('/journeys');
    return list
        .map((e) => Journey.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteJourney(int id) async {
    await _api.deleteJson('/journeys/$id');
  }

  Future<void> clearHistory() async {
    await _api.deleteJson('/journeys');
  }
}
