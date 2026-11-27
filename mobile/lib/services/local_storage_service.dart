import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/journey.dart';
import '../models/place_result.dart';
import '../models/user.dart';
import '../models/user_preferences.dart';

/// Persistent local app state (active journey recovery, recent searches, preferences).
class LocalStorageService {
  LocalStorageService(this._prefs);

  static const String _activeJourneyKey = 'stopmate_active_journey';
  static const String _recentSearchesKey = 'stopmate_recent_searches';
  static const String _preferencesKey = 'stopmate_user_preferences';
  static const String _cachedUserKey = 'stopmate_cached_user';

  final SharedPreferences _prefs;

  Journey? loadActiveJourney() {
    final raw = _prefs.getString(_activeJourneyKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return Journey.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveJourney(Journey? journey) async {
    if (journey == null) {
      await _prefs.remove(_activeJourneyKey);
    } else {
      await _prefs.setString(_activeJourneyKey, jsonEncode(journey.toJson()));
    }
  }

  List<PlaceResult> loadRecentSearches() {
    final raw = _prefs.getString(_recentSearchesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PlaceResult.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> addRecentSearch(PlaceResult place) async {
    final current = loadRecentSearches().toList();
    current.removeWhere(
      (p) =>
          (p.latitude - place.latitude).abs() < 0.0005 &&
          (p.longitude - place.longitude).abs() < 0.0005,
    );
    current.insert(0, place);
    final trimmed = current.take(10).toList();
    await _prefs.setString(
      _recentSearchesKey,
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearRecentSearches() async {
    await _prefs.remove(_recentSearchesKey);
  }

  UserPreferences loadPreferences() {
    final raw = _prefs.getString(_preferencesKey);
    if (raw == null || raw.isEmpty) return const UserPreferences();
    try {
      return UserPreferences.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const UserPreferences();
    }
  }

  Future<void> savePreferences(UserPreferences prefs) async {
    await _prefs.setString(_preferencesKey, jsonEncode(prefs.toJson()));
  }

  User? loadCachedUser() {
    final raw = _prefs.getString(_cachedUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return User.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCachedUser(User? user) async {
    if (user == null) {
      await _prefs.remove(_cachedUserKey);
    } else {
      await _prefs.setString(_cachedUserKey, jsonEncode(user.toJson()));
    }
  }

  Future<void> clearUserSessionData() async {
    await _prefs.remove(_activeJourneyKey);
    await _prefs.remove(_cachedUserKey);
    await _prefs.remove(_recentSearchesKey);
  }
}
