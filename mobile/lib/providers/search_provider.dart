import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/place_result.dart';
import '../services/geocoding_service.dart';
import '../services/local_storage_service.dart';

class SearchProvider extends ChangeNotifier {
  SearchProvider({
    required GeocodingService geocodingService,
    required this._localStorage,
  }) : _geocoding = geocodingService {
    _recentSearches = _localStorage.loadRecentSearches();
  }

  final GeocodingService _geocoding;
  final LocalStorageService _localStorage;

  Timer? _debounce;
  String _query = '';
  List<PlaceResult> _results = const [];
  List<PlaceResult> _recentSearches = const [];
  bool _searching = false;
  String? _error;

  String get query => _query;
  List<PlaceResult> get results => _results;
  List<PlaceResult> get recentSearches => _recentSearches;
  bool get searching => _searching;
  String? get error => _error;

  void onQueryChanged(String value) {
    _query = value;
    _debounce?.cancel();

    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _results = const [];
      _error = null;
      _searching = false;
      notifyListeners();
      return;
    }

    if (trimmed.length < 2) {
      _results = const [];
      _error = 'Type at least 2 characters to search.';
      _searching = false;
      notifyListeners();
      return;
    }

    _searching = true;
    _error = null;
    notifyListeners();

    _debounce = Timer(const Duration(milliseconds: 550), () {
      searchNow(trimmed);
    });
  }

  Future<void> searchNow(String rawQuery) async {
    final trimmed = rawQuery.trim();
    _query = rawQuery;
    if (trimmed.isEmpty) {
      _results = const [];
      _error = 'Enter a place name, landmark, or address.';
      _searching = false;
      notifyListeners();
      return;
    }

    _searching = true;
    _error = null;
    notifyListeners();

    try {
      final fetched = await _geocoding.searchPlaces(trimmed);
      if (_query.trim() == trimmed) {
        _results = fetched;
        if (fetched.isEmpty) {
          _error = 'No stops or landmarks matched "$trimmed". Try a nearby area or pick on map.';
        }
      }
    } on GeocodingException catch (e) {
      if (_query.trim() == trimmed) {
        _results = const [];
        _error = e.message;
      }
    } finally {
      if (_query.trim() == trimmed) {
        _searching = false;
        notifyListeners();
      }
    }
  }

  Future<PlaceResult> reverseGeocodePoint(double lat, double lon) {
    return _geocoding.reverseGeocode(lat, lon);
  }

  Future<void> recordRecentSelection(PlaceResult place) async {
    await _localStorage.addRecentSearch(place);
    _recentSearches = _localStorage.loadRecentSearches();
    notifyListeners();
  }

  Future<void> clearRecent() async {
    await _localStorage.clearRecentSearches();
    _recentSearches = const [];
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
