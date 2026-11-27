import 'package:flutter/foundation.dart';

import '../models/place_result.dart';
import '../services/eta_alert_engine.dart';
import '../services/geocoding_service.dart';
import '../services/location_service.dart';

class LocationProvider extends ChangeNotifier {
  LocationProvider({
    required this._locationService,
    required this._geocodingService,
  });

  final LocationService _locationService;
  final GeocodingService _geocodingService;

  LocationAccessStatus _accessStatus = LocationAccessStatus.denied;
  GpsSample? _currentSample;
  PlaceResult? _currentPlace;
  bool _loading = false;
  String? _error;

  LocationAccessStatus get accessStatus => _accessStatus;
  GpsSample? get currentSample => _currentSample;
  PlaceResult? get currentPlace => _currentPlace;
  bool get loading => _loading;
  String? get error => _error;
  bool get hasFix => _currentSample != null;

  Future<void> refreshStatusAndLocation({bool requestIfNeeded = false}) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _accessStatus = requestIfNeeded
          ? await _locationService.requestPermission()
          : await _locationService.checkStatus();

      if (_accessStatus == LocationAccessStatus.granted) {
        final sample = await _locationService.getCurrentSample();
        if (sample != null) {
          _currentSample = sample;
          _currentPlace = await _geocodingService.reverseGeocode(
            sample.latitude,
            sample.longitude,
          );
        } else {
          _error = 'Waiting for GPS signal. Step near a window or outdoors.';
        }
      } else if (_accessStatus == LocationAccessStatus.serviceDisabled) {
        _error = 'Device GPS is turned off. Enable Location services to track stops.';
      } else if (_accessStatus == LocationAccessStatus.deniedForever) {
        _error = 'Location permission is permanently denied. Enable it in Android Settings.';
      } else {
        _error = 'Location permission is needed to detect your stop.';
      }
    } catch (_) {
      _error = 'Unable to read current GPS location.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void updateFromActiveSample(GpsSample sample) {
    _currentSample = sample;
    notifyListeners();
  }

  Future<bool> openLocationSettings() => _locationService.openLocationSettings();
  Future<bool> openAppSettings() => _locationService.openAppSettings();
}
