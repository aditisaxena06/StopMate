import '../models/saved_destination.dart';
import '../services/api_client.dart';

class DestinationRepository {
  DestinationRepository(this._api);

  final ApiClient _api;

  Future<List<SavedDestination>> listSaved() async {
    final list = await _api.getJsonList('/destinations');
    return list
        .map((e) => SavedDestination.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SavedDestination> createSaved({
    required String label,
    required String placeName,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final data = await _api.postJson(
      '/destinations',
      body: {
        'label': label.trim(),
        'place_name': placeName.trim(),
        'address': address.trim(),
        'latitude': latitude,
        'longitude': longitude,
      },
    );
    return SavedDestination.fromJson(data);
  }

  Future<SavedDestination> renameSaved({
    required int id,
    required String label,
  }) async {
    final data = await _api.patchJson(
      '/destinations/$id',
      body: {'label': label.trim()},
    );
    return SavedDestination.fromJson(data);
  }

  Future<void> deleteSaved(int id) async {
    await _api.deleteJson('/destinations/$id');
  }
}
