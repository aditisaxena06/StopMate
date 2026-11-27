import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_formatters.dart';
import '../../models/journey.dart';
import '../../providers/journey_provider.dart';
import '../../services/eta_alert_engine.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/map_view_widget.dart';
import '../../widgets/status_banner.dart';

class ActiveJourneyScreen extends StatelessWidget {
  const ActiveJourneyScreen({
    super.key,
    required this.onGoHome,
  });

  final VoidCallback onGoHome;

  Future<void> _confirmEnd(BuildContext context, JourneyProvider provider) async {
    final journey = provider.activeJourney;
    if (journey == null) return;

    if (journey.arrivalSent) {
      await provider.endJourney(markCompleted: true);
      onGoHome();
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End active journey?'),
        content: Text(
          'StopMate will stop background GPS tracking and notifications for ${journey.destinationName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Keep tracking'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: const Text('End early'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('complete'),
            style: FilledButton.styleFrom(minimumSize: const Size(110, 42)),
            child: const Text('Mark arrived'),
          ),
        ],
      ),
    );

    if (action == null) return;
    await provider.endJourney(markCompleted: action == 'complete');
    if (context.mounted) {
      onGoHome();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<JourneyProvider>();
    final journey = provider.activeJourney;
    final scheme = Theme.of(context).colorScheme;

    if (journey == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Journey')),
        body: EmptyStateView(
          icon: Icons.directions_bus_outlined,
          title: 'No active journey',
          subtitle: 'Pick a destination from Home to start live arrival alerts.',
          actionLabel: 'Choose destination',
          onAction: onGoHome,
        ),
      );
    }

    final eval = provider.lastEvaluation;
    final sample = provider.lastSample;
    final route = provider.activeRoute;
    final isPaused = journey.status == JourneyStatus.paused;
    final currentLatLng =
        sample != null ? LatLng(sample.latitude, sample.longitude) : null;
    final destLatLng = LatLng(journey.destinationLat, journey.destinationLon);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Active journey'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: journey.arrivalSent
                      ? scheme.secondaryContainer
                      : (isPaused
                          ? scheme.tertiaryContainer
                          : scheme.primaryContainer),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  journey.arrivalSent
                      ? 'Arrived'
                      : (isPaused ? 'Paused' : 'Monitoring'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: journey.arrivalSent
                        ? scheme.onSecondaryContainer
                        : (isPaused
                            ? scheme.onTertiaryContainer
                            : scheme.onPrimaryContainer),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          if (provider.latestMilestoneBanner != null) ...[
            StatusBanner(
              tone: provider.latestMilestoneBanner == AlertMilestone.arrival
                  ? BannerTone.success
                  : BannerTone.info,
              message: provider.latestMilestoneBanner!.body,
            ),
            const SizedBox(height: 12),
          ],
          if (provider.gpsWarning != null) ...[
            StatusBanner(
              tone: BannerTone.warning,
              message: provider.gpsWarning!,
            ),
            const SizedBox(height: 12),
          ],

          // Destination & primary metrics card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DESTINATION',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 0.9,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    journey.destinationName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (journey.destinationAddress.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      journey.destinationAddress,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricTile(
                          label: 'Remaining',
                          value: eval != null
                              ? Formatters.distance(eval.remainingMeters)
                              : '...',
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 38,
                        color: scheme.outline,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: _MetricTile(
                            label: eval?.usingProximityFallback == true
                                ? 'Proximity mode'
                                : 'Est. remaining',
                            value: journey.arrivalSent
                                ? 'Arrived'
                                : (eval?.usingProximityFallback == true
                                    ? 'Distance alerts'
                                    : Formatters.etaMinutes(eval?.etaMinutes)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: provider.progressFraction,
                      minHeight: 7,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    eval?.confidenceReason ??
                        'Monitoring GPS progress towards your destination.',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Live OpenStreetMap view
          SizedBox(
            height: 235,
            child: StopMateMapView(
              currentLocation: currentLatLng,
              destinationLocation: destLatLng,
              routePoints: route?.polyline ?? const [],
              isApproximateRoute: route?.isApproximateFallback ?? true,
              initialCenter: currentLatLng ?? destLatLng,
              initialZoom: 13.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            route == null || route.isApproximateFallback
                ? 'Showing straight-line approximation (road route unavailable).'
                : 'Road route via OpenStreetMap / OSRM • No live vehicle feeds.',
            style: TextStyle(
              fontSize: 11.5,
              color: scheme.onSurfaceVariant,
            ),
          ),

          const SizedBox(height: 16),

          // Alert milestones state
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Wake-up alerts',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _MilestoneChip(label: '10m', sent: journey.alert10Sent),
                      const SizedBox(width: 8),
                      _MilestoneChip(label: '5m', sent: journey.alert5Sent),
                      const SizedBox(width: 8),
                      _MilestoneChip(label: '2m', sent: journey.alert2Sent),
                      const SizedBox(width: 8),
                      _MilestoneChip(label: 'Arrival', sent: journey.arrivalSent),
                    ],
                  ),
                  if (sample != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'GPS accuracy: ±${sample.accuracyMeters.round()} m • Started ${Formatters.timeOnly(journey.startedAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Journey controls
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: journey.arrivalSent
                      ? null
                      : (isPaused
                          ? provider.resumeJourney
                          : provider.pauseJourney),
                  icon: Icon(
                    isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  ),
                  label: Text(isPaused ? 'Resume' : 'Pause'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _confirmEnd(context, provider),
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        journey.arrivalSent ? scheme.secondary : scheme.error,
                    foregroundColor: Colors.white,
                  ),
                  icon: Icon(
                    journey.arrivalSent
                        ? Icons.check_rounded
                        : Icons.stop_rounded,
                  ),
                  label: Text(journey.arrivalSent ? 'Complete' : 'End journey'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _MilestoneChip extends StatelessWidget {
  const _MilestoneChip({required this.label, required this.sent});
  final String label;
  final bool sent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: sent
              ? scheme.secondaryContainer
              : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Icon(
              sent
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              size: 16,
              color: sent ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: sent ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
