import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/geo_utils.dart';
import '../models/journey.dart';
import '../models/place_result.dart';
import '../models/route_info.dart';
import '../models/user_preferences.dart';
import '../repositories/journey_repository.dart';
import '../services/api_client.dart';
import '../services/eta_alert_engine.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/routing_service.dart';

class JourneyProvider extends ChangeNotifier {
  JourneyProvider({
    required this._repository,
    required this._locationService,
    required this._routingService,
    required NotificationGateway notificationGateway,
    EtaAlertEngine? alertEngine,
  })  : _notifications = notificationGateway,
        _engine = alertEngine ?? EtaAlertEngine();

  final JourneyRepository _repository;
  final LocationService _locationService;
  final RoutingService _routingService;
  final NotificationGateway _notifications;
  final EtaAlertEngine _engine;

  StreamSubscription<GpsSample>? _gpsSub;
  UserPreferences _preferences = const UserPreferences();
  void Function(GpsSample sample)? onSampleReceived;

  Journey? _activeJourney;
  RouteInfo? _activeRoute;
  GpsSample? _lastSample;
  EtaEvaluation? _lastEvaluation;
  List<Journey> _history = const [];
  bool _loading = false;
  bool _historyLoading = false;
  String? _error;
  String? _gpsWarning;
  AlertMilestone? _latestMilestoneBanner;

  Journey? get activeJourney => _activeJourney;
  RouteInfo? get activeRoute => _activeRoute;
  GpsSample? get lastSample => _lastSample;
  EtaEvaluation? get lastEvaluation => _lastEvaluation;
  List<Journey> get history => _history;
  bool get loading => _loading;
  bool get historyLoading => _historyLoading;
  String? get error => _error;
  String? get gpsWarning => _gpsWarning;
  AlertMilestone? get latestMilestoneBanner => _latestMilestoneBanner;
  bool get hasOngoingJourney =>
      _activeJourney != null && _activeJourney!.isOngoing;

  void syncPreferences(UserPreferences prefs) {
    _preferences = prefs;
  }

  /// Restores any ongoing journey persisted locally or on the backend after app restart.
  Future<void> restoreOngoingJourney() async {
    final restored = await _repository.fetchActiveJourney();
    if (restored == null || !restored.isOngoing) {
      return;
    }

    _activeJourney = restored;
    _engine.reset();
    await _loadRoute(
      originLat: restored.originLat,
      originLon: restored.originLon,
      destLat: restored.destinationLat,
      destLon: restored.destinationLon,
    );

    if (restored.status == JourneyStatus.active) {
      await _startGpsStream(restored.destinationName);
    }
    notifyListeners();
  }

  Future<bool> startJourney({
    required PlaceResult destination,
    required GpsSample originSample,
    required String originName,
  }) async {
    if (hasOngoingJourney) {
      _error = 'An active journey is already in progress. End it before starting a new one.';
      notifyListeners();
      return false;
    }

    _loading = true;
    _error = null;
    _gpsWarning = null;
    _latestMilestoneBanner = null;
    notifyListeners();

    try {
      final status = await _locationService.requestPermission();
      if (status != LocationAccessStatus.granted) {
        _error = status == LocationAccessStatus.serviceDisabled
            ? 'Turn on device GPS before starting a journey.'
            : 'Location permission is required to monitor your stop.';
        return false;
      }

      await _notifications.requestPermission();

      final route = await _routingService.fetchRoute(
        originLat: originSample.latitude,
        originLon: originSample.longitude,
        destLat: destination.latitude,
        destLon: destination.longitude,
      );

      final journey = await _repository.startJourney(
        originName: originName,
        originLat: originSample.latitude,
        originLon: originSample.longitude,
        destinationName: destination.name,
        destinationAddress: destination.displayAddress,
        destinationLat: destination.latitude,
        destinationLon: destination.longitude,
        initialDistanceMeters: route.distanceMeters,
      );

      _engine.reset();
      _activeJourney = journey;
      _activeRoute = route;
      _lastSample = originSample;
      _evaluateSample(originSample);
      await _startGpsStream(journey.destinationName);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Could not start journey. Please try again.';
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> pauseJourney() async {
    final current = _activeJourney;
    if (current == null || current.status != JourneyStatus.active) return;

    await _stopGpsStream();
    final paused = current.copyWith(status: JourneyStatus.paused);
    _activeJourney = await _repository.syncJourneyState(paused);
    notifyListeners();
  }

  Future<void> resumeJourney() async {
    final current = _activeJourney;
    if (current == null || current.status != JourneyStatus.paused) return;

    final status = await _locationService.requestPermission();
    if (status != LocationAccessStatus.granted) {
      _gpsWarning = 'Enable GPS and location permission to resume tracking.';
      notifyListeners();
      return;
    }

    final resumed = current.copyWith(status: JourneyStatus.active);
    _activeJourney = await _repository.syncJourneyState(resumed);
    await _startGpsStream(resumed.destinationName);
    notifyListeners();
  }

  Future<void> endJourney({bool markCompleted = false}) async {
    final current = _activeJourney;
    if (current == null) return;

    await _stopGpsStream();
    final finalStatus = (markCompleted || current.arrivalSent)
        ? JourneyStatus.completed
        : JourneyStatus.cancelled;

    final ended = current.copyWith(
      status: finalStatus,
      endedAt: DateTime.now().toUtc(),
    );
    await _repository.syncJourneyState(ended);

    _activeJourney = null;
    _activeRoute = null;
    _lastEvaluation = null;
    _gpsWarning = null;
    _latestMilestoneBanner = null;
    _engine.reset();
    notifyListeners();
    await loadHistory();
  }

  Future<void> loadHistory() async {
    _historyLoading = true;
    notifyListeners();
    try {
      _history = await _repository.fetchHistory();
    } catch (_) {
      // Preserve last loaded list when offline.
    } finally {
      _historyLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteHistoryItem(int id) async {
    try {
      await _repository.deleteJourney(id);
      _history = _history.where((j) => j.id != id).toList();
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Future<void> clearHistory() async {
    try {
      await _repository.clearHistory();
      _history = const [];
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Future<void> handleLogout() async {
    await _stopGpsStream();
    _activeJourney = null;
    _activeRoute = null;
    _lastSample = null;
    _lastEvaluation = null;
    _history = const [];
    _error = null;
    _gpsWarning = null;
    _latestMilestoneBanner = null;
    _engine.reset();
    notifyListeners();
  }

  /// Exposed for deterministic unit/integration testing of incoming GPS updates.
  @visibleForTesting
  Future<void> processGpsSampleForTest(GpsSample sample) async {
    await _handleIncomingSample(sample);
  }

  Future<void> _loadRoute({
    required double originLat,
    required double originLon,
    required double destLat,
    required double destLon,
  }) async {
    _activeRoute = await _routingService.fetchRoute(
      originLat: originLat,
      originLon: originLon,
      destLat: destLat,
      destLon: destLon,
    );
  }

  Future<void> _startGpsStream(String destinationName) async {
    await _stopGpsStream();
    _gpsWarning = null;
    _gpsSub = _locationService
        .startForegroundTracking(destinationName: destinationName)
        .listen(
      (sample) {
        _gpsWarning = null;
        _handleIncomingSample(sample);
      },
      onError: (_) {
        _gpsWarning =
            'GPS signal temporarily interrupted. Monitoring will resume automatically.';
        notifyListeners();
      },
    );
  }

  Future<void> _stopGpsStream() async {
    await _gpsSub?.cancel();
    _gpsSub = null;
  }

  Future<void> _handleIncomingSample(GpsSample sample) async {
    _lastSample = sample;
    onSampleReceived?.call(sample);
    await _evaluateSample(sample);
    notifyListeners();
  }

  Future<void> _evaluateSample(GpsSample sample) async {
    final current = _activeJourney;
    if (current == null) return;

    final route = _activeRoute;
    double? baselineSpeed;
    if (route != null && route.durationSeconds > 10) {
      baselineSpeed = route.distanceMeters / route.durationSeconds;
    }

    final eval = _engine.evaluate(
      journey: current,
      sample: sample,
      preferences: _preferences,
      routePoints: route?.polyline ?? const [],
      baselineSpeedMps: baselineSpeed,
    );

    _lastEvaluation = eval;

    if (!identical(eval.updatedJourney, current)) {
      _activeJourney = eval.updatedJourney;
      await _repository.persistLocalActiveJourney(eval.updatedJourney);
      unawaited(_repository.syncJourneyState(eval.updatedJourney));
    }

    if (eval.triggeredAlert != null) {
      _latestMilestoneBanner = eval.triggeredAlert;
      await _notifications.showMilestoneAlert(
        milestone: eval.triggeredAlert!,
        destinationName: current.destinationName,
        preferences: _preferences,
      );
    }
  }

  double get progressFraction {
    final journey = _activeJourney;
    final eval = _lastEvaluation;
    if (journey == null) return 0;

    final total = journey.initialDistanceMeters ??
        GeoUtils.haversineMeters(
          journey.originLat,
          journey.originLon,
          journey.destinationLat,
          journey.destinationLon,
        );
    if (total <= 1) return 1.0;

    final remaining = eval?.remainingMeters ?? total;
    final done = (total - remaining) / total;
    return done.clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    super.dispose();
  }
}
