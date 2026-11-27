import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../core/config/app_config.dart';
import '../core/utils/geo_utils.dart';
import '../models/journey.dart';
import '../models/user_preferences.dart';

enum AlertMilestone {
  tenMinutes(
    title: '10 minutes away',
    body: 'Your destination is approaching! Approximately 10 minutes remaining.',
  ),
  fiveMinutes(
    title: '5 minutes away',
    body: 'Get ready! Your stop is about 5 minutes away.',
  ),
  twoMinutes(
    title: '2 minutes away',
    body: 'Almost there! Your destination is very close.',
  ),
  arrival(
    title: 'Destination reached',
    body: "You've reached your destination!",
  );

  const AlertMilestone({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;
}

enum EtaConfidence {
  high,
  medium,
  low,
}

class GpsSample {
  const GpsSample({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.speedMetersPerSecond,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final double speedMetersPerSecond;
  final DateTime timestamp;
}

class EtaEvaluation {
  const EtaEvaluation({
    required this.updatedJourney,
    required this.remainingMeters,
    required this.etaMinutes,
    required this.confidence,
    required this.confidenceReason,
    required this.usingProximityFallback,
    required this.triggeredAlert,
    required this.consecutiveArrivalFixes,
  });

  final Journey updatedJourney;
  final double remainingMeters;
  final double? etaMinutes;
  final EtaConfidence confidence;
  final String confidenceReason;
  final bool usingProximityFallback;
  final AlertMilestone? triggeredAlert;
  final int consecutiveArrivalFixes;
}

/// Evaluates updated GPS fixes to compute honest ETA, confidence, arrival
/// confirmation, and deduplicated wake-up alerts.
class EtaAlertEngine {
  EtaAlertEngine({
    this.arrivalRadiusMeters = AppConfig.arrivalRadiusMeters,
    this.requiredArrivalConfirmations = AppConfig.requiredArrivalConfirmations,
    this.maxReliableAccuracyMeters = AppConfig.maxReliableAccuracyMeters,
  });

  final double arrivalRadiusMeters;
  final int requiredArrivalConfirmations;
  final double maxReliableAccuracyMeters;

  double? _smoothedSpeedMps;
  int _validMovingSamples = 0;
  int _consecutiveArrivalFixes = 0;
  GpsSample? _previousSample;

  void reset() {
    _smoothedSpeedMps = null;
    _validMovingSamples = 0;
    _consecutiveArrivalFixes = 0;
    _previousSample = null;
  }

  /// Evaluates a new GPS sample against the active [journey] and optional
  /// OSRM route geometry + baseline speed.
  EtaEvaluation evaluate({
    required Journey journey,
    required GpsSample sample,
    required UserPreferences preferences,
    List<LatLng> routePoints = const [],
    double? baselineSpeedMps,
  }) {
    final remainingMeters = GeoUtils.remainingDistanceAlongRoute(
      currentLat: sample.latitude,
      currentLon: sample.longitude,
      destLat: journey.destinationLat,
      destLon: journey.destinationLon,
      routePoints: routePoints,
    );

    final directMeters = GeoUtils.haversineMeters(
      sample.latitude,
      sample.longitude,
      journey.destinationLat,
      journey.destinationLon,
    );

    final accuracyGood =
        sample.accuracyMeters > 0 && sample.accuracyMeters <= maxReliableAccuracyMeters;

    // Derive observed speed from GPS sensor or distance/time delta when sensor speed is missing.
    double? observedSpeed = _extractValidSpeed(sample);

    if (accuracyGood && observedSpeed != null) {
      if (_smoothedSpeedMps == null) {
        _smoothedSpeedMps = observedSpeed;
      } else {
        _smoothedSpeedMps = 0.35 * observedSpeed + 0.65 * _smoothedSpeedMps!;
      }
      if (observedSpeed >= 1.2) {
        _validMovingSamples++;
      }
    }

    if (accuracyGood) {
      _previousSample = sample;
    }

    // Confirm arrival only after multiple valid fixes inside arrival radius.
    if (accuracyGood && directMeters <= arrivalRadiusMeters) {
      _consecutiveArrivalFixes++;
    } else if (directMeters > arrivalRadiusMeters * 1.35) {
      _consecutiveArrivalFixes = 0;
    }

    // Determine effective speed and ETA confidence honestly.
    final (effectiveSpeed, confidence, reason) = _computeSpeedAndConfidence(
      accuracyGood: accuracyGood,
      accuracyMeters: sample.accuracyMeters,
      baselineSpeedMps: baselineSpeedMps,
    );

    final double? etaMinutes = (effectiveSpeed != null && effectiveSpeed >= 1.0)
        ? (remainingMeters / effectiveSpeed) / 60.0
        : null;

    // Do not trigger alerts if paused or already arrived.
    if (journey.status != JourneyStatus.active) {
      return EtaEvaluation(
        updatedJourney: journey,
        remainingMeters: remainingMeters,
        etaMinutes: etaMinutes,
        confidence: confidence,
        confidenceReason: reason,
        usingProximityFallback: false,
        triggeredAlert: null,
        consecutiveArrivalFixes: _consecutiveArrivalFixes,
      );
    }

    var updated = journey;
    AlertMilestone? toTrigger;
    var usedProximityFallback = false;

    // 1. Arrival alert (requires multi-fix verification)
    if (!updated.arrivalSent &&
        _consecutiveArrivalFixes >= requiredArrivalConfirmations) {
      toTrigger = AlertMilestone.arrival;
      updated = updated.copyWith(
        alert10Sent: true,
        alert5Sent: true,
        alert2Sent: true,
        arrivalSent: true,
      );
    } else if (etaMinutes != null && confidence != EtaConfidence.low) {
      // 2. Time-based ETA alerts (most urgent milestone wins; missed earlier ones marked handled)
      if (!updated.alert2Sent && etaMinutes <= 2.3) {
        if (preferences.alert2MinEnabled) {
          toTrigger = AlertMilestone.twoMinutes;
        }
        updated = updated.copyWith(
          alert10Sent: true,
          alert5Sent: true,
          alert2Sent: true,
        );
      } else if (!updated.alert5Sent && etaMinutes <= 5.4) {
        if (preferences.alert5MinEnabled) {
          toTrigger = AlertMilestone.fiveMinutes;
        }
        updated = updated.copyWith(
          alert10Sent: true,
          alert5Sent: true,
        );
      } else if (!updated.alert10Sent && etaMinutes <= 10.5) {
        if (preferences.alert10MinEnabled) {
          toTrigger = AlertMilestone.tenMinutes;
        }
        updated = updated.copyWith(alert10Sent: true);
      }
    } else if (accuracyGood) {
      // 3. Safe distance-based fallback when ETA confidence is low (e.g., stationary or no baseline route)
      usedProximityFallback = true;
      if (!updated.alert2Sent && remainingMeters <= 750) {
        if (preferences.alert2MinEnabled) {
          toTrigger = AlertMilestone.twoMinutes;
        }
        updated = updated.copyWith(
          alert10Sent: true,
          alert5Sent: true,
          alert2Sent: true,
        );
      } else if (!updated.alert5Sent && remainingMeters <= 2000) {
        if (preferences.alert5MinEnabled) {
          toTrigger = AlertMilestone.fiveMinutes;
        }
        updated = updated.copyWith(
          alert10Sent: true,
          alert5Sent: true,
        );
      } else if (!updated.alert10Sent && remainingMeters <= 4200) {
        if (preferences.alert10MinEnabled) {
          toTrigger = AlertMilestone.tenMinutes;
        }
        updated = updated.copyWith(alert10Sent: true);
      }
    }

    return EtaEvaluation(
      updatedJourney: updated,
      remainingMeters: remainingMeters,
      etaMinutes: etaMinutes,
      confidence: confidence,
      confidenceReason: reason,
      usingProximityFallback: usedProximityFallback,
      triggeredAlert: toTrigger,
      consecutiveArrivalFixes: _consecutiveArrivalFixes,
    );
  }

  double? _extractValidSpeed(GpsSample sample) {
    double candidate = sample.speedMetersPerSecond;
    if (candidate <= 0.1 && _previousSample != null) {
      final dt = sample.timestamp.difference(_previousSample!.timestamp).inMilliseconds / 1000.0;
      if (dt >= 3.0 && dt <= 120.0) {
        final dist = GeoUtils.haversineMeters(
          _previousSample!.latitude,
          _previousSample!.longitude,
          sample.latitude,
          sample.longitude,
        );
        candidate = dist / dt;
      }
    }
    if (candidate.isNaN || candidate.isInfinite || candidate < 0) {
      return null;
    }
    // Clamp unrealistic GPS spikes (> 162 km/h = 45 m/s)
    return math.min(candidate, 45.0);
  }

  (double?, EtaConfidence, String) _computeSpeedAndConfidence({
    required bool accuracyGood,
    required double accuracyMeters,
    required double? baselineSpeedMps,
  }) {
    if (!accuracyGood) {
      return (
        baselineSpeedMps,
        EtaConfidence.low,
        'Weak GPS signal (±${accuracyMeters.round()} m). Using distance safety alerts.',
      );
    }

    final observed = _smoothedSpeedMps;
    if (observed != null && observed >= 1.5 && _validMovingSamples >= 2) {
      if (baselineSpeedMps != null && baselineSpeedMps >= 1.5) {
        final blended = 0.7 * observed + 0.3 * baselineSpeedMps;
        return (
          blended,
          EtaConfidence.high,
          'Estimated from your current travel speed and road route.',
        );
      }
      return (
        observed,
        EtaConfidence.medium,
        'Estimated from your recent GPS speed (no live transit feed).',
      );
    }

    if (baselineSpeedMps != null && baselineSpeedMps >= 1.5) {
      return (
        baselineSpeedMps,
        EtaConfidence.medium,
        'Waiting for steady movement; using approximate road travel speed.',
      );
    }

    return (
      null,
      EtaConfidence.low,
      'Low speed or stationary. Proximity distance alerts remain active.',
    );
  }
}
