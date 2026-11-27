import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'eta_alert_engine.dart';

enum LocationAccessStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

abstract class LocationService {
  Future<LocationAccessStatus> checkStatus();
  Future<LocationAccessStatus> requestPermission();
  Future<GpsSample?> getCurrentSample();
  Stream<GpsSample> startForegroundTracking({
    required String destinationName,
  });
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
}

/// Real GPS and Android Foreground Service location provider backed by Geolocator.
class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationAccessStatus> checkStatus() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationAccessStatus.serviceDisabled;
    }

    final permission = await Geolocator.checkPermission();
    return _mapPermission(permission);
  }

  @override
  Future<LocationAccessStatus> requestPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationAccessStatus.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return _mapPermission(permission);
  }

  @override
  Future<GpsSample?> getCurrentSample() async {
    final status = await checkStatus();
    if (status != LocationAccessStatus.granted) {
      return null;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return _toSample(pos);
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      return last != null ? _toSample(last) : null;
    }
  }

  @override
  Stream<GpsSample> startForegroundTracking({
    required String destinationName,
  }) {
    late final LocationSettings settings;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
        intervalDuration: const Duration(seconds: 10),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: 'StopMate tracking active',
          notificationText: 'Watching your stop: $destinationName',
          notificationChannelName: 'Active Journey Tracking',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    } else {
      settings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      );
    }

    return Geolocator.getPositionStream(locationSettings: settings)
        .map(_toSample);
  }

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  LocationAccessStatus _mapPermission(LocationPermission permission) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationAccessStatus.granted;
      case LocationPermission.denied:
        return LocationAccessStatus.denied;
      case LocationPermission.deniedForever:
        return LocationAccessStatus.deniedForever;
      case LocationPermission.unableToDetermine:
        return LocationAccessStatus.denied;
    }
  }

  GpsSample _toSample(Position pos) {
    return GpsSample(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracyMeters: pos.accuracy,
      speedMetersPerSecond: pos.speed < 0 ? 0 : pos.speed,
      timestamp: pos.timestamp,
    );
  }
}
