import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_formatters.dart';
import '../../models/place_result.dart';
import '../../providers/auth_provider.dart';
import '../../providers/journey_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/places_provider.dart';
import '../../providers/search_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/destination_tile.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/stopmate_logo.dart';
import '../search/destination_review_sheet.dart';
import '../search/destination_search_screen.dart';
import '../search/map_picker_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenJourneyTab,
    required this.onOpenProfileTab,
    required this.onOpenSettings,
  });

  final VoidCallback onOpenJourneyTab;
  final VoidCallback onOpenProfileTab;
  final VoidCallback onOpenSettings;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _openSearch(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DestinationSearchScreen(
          onJourneyStarted: onOpenJourneyTab,
        ),
      ),
    );
  }

  Future<void> _openMapPicker(BuildContext context) async {
    final picked = await Navigator.of(context).push<PlaceResult>(
      MaterialPageRoute<PlaceResult>(
        builder: (_) => const MapPickerScreen(),
      ),
    );
    if (picked != null && context.mounted) {
      await DestinationReviewSheet.show(
        context,
        place: picked,
        onJourneyStarted: onOpenJourneyTab,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final location = context.watch<LocationProvider>();
    final places = context.watch<PlacesProvider>();
    final search = context.watch<SearchProvider>();
    final journey = context.watch<JourneyProvider>();
    final scheme = Theme.of(context).colorScheme;

    final firstName = (auth.user?.name ?? 'Traveller').split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: const StopMateLogo(size: 30, showWordmark: true),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: onOpenSettings,
          ),
          IconButton(
            tooltip: 'Profile',
            icon: CircleAvatar(
              radius: 15,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                firstName.isNotEmpty ? firstName[0].toUpperCase() : 'S',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            onPressed: onOpenProfileTab,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            location.refreshStatusAndLocation(),
            places.loadPlaces(),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Text(
              '${_greeting()}, $firstName',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
            ),
            const SizedBox(height: 6),
            _CurrentLocationRow(location: location),
            const SizedBox(height: 16),

            if (journey.hasOngoingJourney) ...[
              _ActiveJourneySummaryCard(
                journey: journey,
                onTap: onOpenJourneyTab,
              ),
              const SizedBox(height: 18),
            ],

            // Primary destination selection surface
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Where are you heading?',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pick your stop and rest easy — StopMate wakes you 10, 5, and 2 minutes before arrival.',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: () => _openSearch(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: scheme.outline),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded, color: scheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Search bus stop, metro, or landmark',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _openSearch(context),
                            icon: const Icon(Icons.navigation_outlined, size: 19),
                            label: const Text('Start journey'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openMapPicker(context),
                            icon: const Icon(Icons.map_outlined, size: 19),
                            label: const Text('Pick on map'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 22),
            Text(
              'Saved places',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 8),
            if (places.places.isEmpty)
              Card(
                child: EmptyStateView(
                  icon: Icons.bookmark_border_rounded,
                  title: 'No saved stops yet',
                  subtitle:
                      'Save Home, Office, or your College stop for one-tap journeys.',
                  actionLabel: 'Add destination',
                  onAction: () => _openSearch(context),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (int i = 0; i < places.places.length; i++) ...[
                      if (i > 0) Divider(color: scheme.outline),
                      DestinationTile(
                        title: places.places[i].label,
                        subtitle:
                            '${places.places[i].placeName} • ${places.places[i].address}',
                        icon: Icons.bookmark_outline_rounded,
                        trailing: Icon(
                          Icons.play_circle_outline_rounded,
                          color: scheme.secondary,
                        ),
                        onTap: () => DestinationReviewSheet.show(
                          context,
                          place: PlaceResult(
                            name: places.places[i].placeName,
                            displayAddress: places.places[i].address,
                            latitude: places.places[i].latitude,
                            longitude: places.places[i].longitude,
                          ),
                          onJourneyStarted: onOpenJourneyTab,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            if (search.recentSearches.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                'Recent destinations',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    for (int i = 0;
                        i < search.recentSearches.take(4).length;
                        i++) ...[
                      if (i > 0) Divider(color: scheme.outline),
                      DestinationTile(
                        title: search.recentSearches[i].name,
                        subtitle: search.recentSearches[i].displayAddress,
                        icon: Icons.history_rounded,
                        onTap: () => DestinationReviewSheet.show(
                          context,
                          place: search.recentSearches[i],
                          onJourneyStarted: onOpenJourneyTab,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CurrentLocationRow extends StatelessWidget {
  const _CurrentLocationRow({required this.location});
  final LocationProvider location;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (location.accessStatus != LocationAccessStatus.granted) {
      return StatusBanner(
        tone: BannerTone.warning,
        message: location.error ?? 'Enable GPS permission to detect your current location.',
        actionLabel: location.accessStatus == LocationAccessStatus.serviceDisabled
            ? 'GPS Settings'
            : location.accessStatus == LocationAccessStatus.deniedForever
                ? 'App Settings'
                : 'Allow',
        onAction: () {
          if (location.accessStatus == LocationAccessStatus.serviceDisabled) {
            location.openLocationSettings();
          } else if (location.accessStatus == LocationAccessStatus.deniedForever) {
            location.openAppSettings();
          } else {
            location.refreshStatusAndLocation(requestIfNeeded: true);
          }
        },
      );
    }

    final text = location.loading
        ? 'Detecting current location...'
        : (location.currentPlace != null
            ? '${location.currentPlace!.name}, ${location.currentPlace!.displayAddress}'
            : (location.error ?? 'Waiting for GPS fix'));

    return Row(
      children: [
        Icon(Icons.my_location_rounded, size: 16, color: scheme.secondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Refresh location',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          onPressed: location.loading
              ? null
              : () => location.refreshStatusAndLocation(requestIfNeeded: true),
        ),
      ],
    );
  }
}

class _ActiveJourneySummaryCard extends StatelessWidget {
  const _ActiveJourneySummaryCard({
    required this.journey,
    required this.onTap,
  });

  final JourneyProvider journey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = journey.activeJourney!;
    final eval = journey.lastEvaluation;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      color: scheme.primaryContainer,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.directions_transit_filled_outlined,
                  color: scheme.onPrimaryContainer, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active.status.name == 'paused'
                          ? 'Journey paused'
                          : 'Active journey',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      active.destinationName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      eval != null
                          ? '${Formatters.distance(eval.remainingMeters)} left • ETA ${Formatters.etaMinutes(eval.etaMinutes)}'
                          : 'Tap to view live tracking',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: scheme.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}
