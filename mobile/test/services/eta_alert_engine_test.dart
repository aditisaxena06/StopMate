import 'package:flutter_test/flutter_test.dart';
import 'package:stopmate/models/journey.dart';
import 'package:stopmate/models/user_preferences.dart';
import 'package:stopmate/services/eta_alert_engine.dart';

void main() {
  Journey baseJourney() => Journey(
        id: 1,
        originName: 'Miyapur Metro',
        originLat: 17.4967,
        originLon: 78.3614,
        destinationName: 'Ameerpet Metro',
        destinationAddress: 'Ameerpet, Hyderabad',
        destinationLat: 17.4375,
        destinationLon: 78.4483,
        status: JourneyStatus.active,
        startedAt: DateTime.utc(2026, 11, 26, 8, 0),
        initialDistanceMeters: 11200,
      );

  GpsSample sampleAt({
    required double lat,
    required double lon,
    double accuracy = 12,
    double speed = 10, // ~36 km/h = 600 m/min
    int minuteOffset = 0,
  }) {
    return GpsSample(
      latitude: lat,
      longitude: lon,
      accuracyMeters: accuracy,
      speedMetersPerSecond: speed,
      timestamp: DateTime.utc(2026, 11, 26, 8, minuteOffset),
    );
  }

  group('EtaAlertEngine', () {
    test('fires 10m, 5m, 2m, and arrival alerts sequentially without duplicates', () {
      final engine = EtaAlertEngine();
      const prefs = UserPreferences();
      var journey = baseJourney();

      // Warm up speed with 2 moving samples (~10 m/s = 600 m/min)
      // Dest is (17.4375, 78.4483). Moving northwest along lon:
      // 0.01 deg lon at 17.44N is ~1060m
      var eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.3700, speed: 10, minuteOffset: 1),
        preferences: prefs,
      );
      journey = eval.updatedJourney;
      expect(eval.triggeredAlert, isNull); // ~8.3 km (~13.8 min)

      // ~5.5 km away (~9.1 min at 10 m/s) -> triggers 10m alert
      eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.3960, speed: 10, minuteOffset: 4),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, AlertMilestone.tenMinutes);
      journey = eval.updatedJourney;
      expect(journey.alert10Sent, isTrue);

      // Same zone again -> no duplicate 10m alert
      eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.3980, speed: 10, minuteOffset: 5),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, isNull);

      // ~2.8 km away (~4.6 min at 10 m/s) -> triggers 5m alert
      eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.4220, speed: 10, minuteOffset: 8),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, AlertMilestone.fiveMinutes);
      journey = eval.updatedJourney;
      expect(journey.alert5Sent, isTrue);

      // ~1.0 km away (~1.7 min at 10 m/s) -> triggers 2m alert
      eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.4388, speed: 10, minuteOffset: 11),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, AlertMilestone.twoMinutes);
      journey = eval.updatedJourney;
      expect(journey.alert2Sent, isTrue);

      // First fix inside 180m arrival radius -> waits for 2nd confirmation fix
      eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.4475, speed: 4, minuteOffset: 12),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, isNull);
      expect(eval.consecutiveArrivalFixes, 1);

      // Second consecutive valid fix inside arrival radius -> Arrival!
      eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.4480, speed: 2, minuteOffset: 13),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, AlertMilestone.arrival);
      expect(eval.updatedJourney.arrivalSent, isTrue);

      // Subsequent fix at stop -> no duplicate arrival
      eval = engine.evaluate(
        journey: eval.updatedJourney,
        sample: sampleAt(lat: 17.4375, lon: 78.4482, speed: 0.5, minuteOffset: 14),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, isNull);
    });

    test('ignores single inaccurate GPS spike near destination', () {
      final engine = EtaAlertEngine();
      const prefs = UserPreferences();
      final journey = baseJourney();

      // Inaccurate GPS jump (150m accuracy > 80m threshold) right on destination
      final eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(
          lat: 17.4375,
          lon: 78.4483,
          accuracy: 150,
          speed: 0,
          minuteOffset: 1,
        ),
        preferences: prefs,
      );

      expect(eval.confidence, EtaConfidence.low);
      expect(eval.triggeredAlert, isNull);
      expect(eval.updatedJourney.arrivalSent, isFalse);
      expect(eval.consecutiveArrivalFixes, 0);
    });

    test('preserves already-sent alerts across simulated app restart', () {
      final engine = EtaAlertEngine();
      const prefs = UserPreferences();
      final restored = baseJourney().copyWith(
        alert10Sent: true,
        alert5Sent: true,
      );

      // Warm up speed in 5-min zone: must NOT re-trigger 10m or 5m
      var eval = engine.evaluate(
        journey: restored,
        sample: sampleAt(lat: 17.4375, lon: 78.4200, speed: 10, minuteOffset: 1),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, isNull);

      eval = engine.evaluate(
        journey: eval.updatedJourney,
        sample: sampleAt(lat: 17.4375, lon: 78.4220, speed: 10, minuteOffset: 2),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, isNull);

      // Entering 2-min zone still triggers 2m alert cleanly
      eval = engine.evaluate(
        journey: eval.updatedJourney,
        sample: sampleAt(lat: 17.4375, lon: 78.4390, speed: 10, minuteOffset: 4),
        preferences: prefs,
      );
      expect(eval.triggeredAlert, AlertMilestone.twoMinutes);
    });

    test('handles ETA slowdown without duplicating alerts', () {
      final engine = EtaAlertEngine();
      const prefs = UserPreferences();
      var journey = baseJourney();

      // Establish ~10 m/s speed and trigger 10m alert (~5.5 km away)
      journey = engine
          .evaluate(
            journey: journey,
            sample: sampleAt(lat: 17.4375, lon: 78.3950, speed: 10, minuteOffset: 1),
            preferences: prefs,
          )
          .updatedJourney;
      final firstEval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.3970, speed: 10, minuteOffset: 2),
        preferences: prefs,
      );
      expect(firstEval.triggeredAlert, AlertMilestone.tenMinutes);
      journey = firstEval.updatedJourney;

      // Traffic slows to 4 m/s -> ETA rises back > 12 min
      final slowEval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.4000, speed: 3, minuteOffset: 5),
        preferences: prefs,
      );
      expect(slowEval.etaMinutes, greaterThan(10));
      expect(slowEval.triggeredAlert, isNull);
    });

    test('uses proximity fallback when ETA confidence is low (stationary/no baseline)', () {
      final engine = EtaAlertEngine();
      const prefs = UserPreferences();
      final journey = baseJourney();

      // Stationary (speed 0) with good GPS accuracy at ~1.6 km from destination -> 5m proximity fallback
      final eval = engine.evaluate(
        journey: journey,
        sample: sampleAt(lat: 17.4375, lon: 78.4335, speed: 0, minuteOffset: 1),
        preferences: prefs,
      );
      expect(eval.confidence, EtaConfidence.low);
      expect(eval.usingProximityFallback, isTrue);
      expect(eval.triggeredAlert, AlertMilestone.fiveMinutes);
    });
  });
}
