import 'package:flutter/foundation.dart';

import '../models/saved_destination.dart';
import '../repositories/destination_repository.dart';
import '../services/api_client.dart';

class PlacesProvider extends ChangeNotifier {
  PlacesProvider(this._repository);

  final DestinationRepository _repository;

  List<SavedDestination> _places = const [];
  bool _loading = false;
  String? _error;

  List<SavedDestination> get places => _places;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> loadPlaces() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _places = await _repository.listSaved();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Unable to load saved places.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> savePlace({
    required String label,
    required String placeName,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    _error = null;
    try {
      final created = await _repository.createSaved(
        label: label,
        placeName: placeName,
        address: address,
        latitude: latitude,
        longitude: longitude,
      );
      _places = [created, ..._places];
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Could not save destination.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> renamePlace(int id, String newLabel) async {
    _error = null;
    try {
      final updated = await _repository.renameSaved(id: id, label: newLabel);
      _places = _places.map((p) => p.id == id ? updated : p).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Could not update label.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> removePlace(int id) async {
    _error = null;
    try {
      await _repository.deleteSaved(id);
      _places = _places.where((p) => p.id != id).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Could not remove saved place.';
      notifyListeners();
      return false;
    }
  }

  void clear() {
    _places = const [];
    _error = null;
    notifyListeners();
  }
}
