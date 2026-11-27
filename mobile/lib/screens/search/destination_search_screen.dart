import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/place_result.dart';
import '../../providers/places_provider.dart';
import '../../providers/search_provider.dart';
import '../../widgets/destination_tile.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/status_banner.dart';
import 'destination_review_sheet.dart';
import 'map_picker_screen.dart';

class DestinationSearchScreen extends StatefulWidget {
  const DestinationSearchScreen({
    super.key,
    this.onJourneyStarted,
  });

  final VoidCallback? onJourneyStarted;

  @override
  State<DestinationSearchScreen> createState() => _DestinationSearchScreenState();
}

class _DestinationSearchScreenState extends State<DestinationSearchScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openMapPicker() async {
    final picked = await Navigator.of(context).push<PlaceResult>(
      MaterialPageRoute<PlaceResult>(
        builder: (_) => const MapPickerScreen(),
      ),
    );
    if (picked != null && mounted) {
      await _reviewPlace(picked);
    }
  }

  Future<void> _reviewPlace(PlaceResult place) async {
    await DestinationReviewSheet.show(
      context,
      place: place,
      onJourneyStarted: () {
        if (mounted) {
          Navigator.of(context).pop();
          widget.onJourneyStarted?.call();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final search = context.watch<SearchProvider>();
    final places = context.watch<PlacesProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select destination'),
        actions: [
          TextButton.icon(
            onPressed: _openMapPicker,
            icon: const Icon(Icons.map_outlined, size: 19),
            label: const Text('Map'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: search.onQueryChanged,
              onSubmitted: search.searchNow,
              decoration: InputDecoration(
                hintText: 'Stop, metro station, landmark, or address',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          search.onQueryChanged('');
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          if (search.searching) const LinearProgressIndicator(minHeight: 2),
          if (search.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: StatusBanner(
                tone: BannerTone.warning,
                message: search.error!,
              ),
            ),
          Expanded(
            child: _buildBody(search, places, scheme),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    SearchProvider search,
    PlacesProvider places,
    ColorScheme scheme,
  ) {
    if (_controller.text.trim().isNotEmpty) {
      if (search.results.isEmpty && !search.searching) {
        return EmptyStateView(
          icon: Icons.location_searching_rounded,
          title: 'No matching locations',
          subtitle:
              'Try a landmark, metro station, or neighborhood name—or pick your stop directly on the map.',
          actionLabel: 'Pick on map',
          onAction: _openMapPicker,
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: search.results.length,
        separatorBuilder: (_, _) => Divider(color: scheme.outline),
        itemBuilder: (_, index) {
          final item = search.results[index];
          return DestinationTile(
            title: item.name,
            subtitle: item.displayAddress,
            icon: Icons.place_outlined,
            badge: item.category,
            onTap: () => _reviewPlace(item),
          );
        },
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Card(
          child: DestinationTile(
            title: 'Choose destination on map',
            subtitle: 'Tap any bus stop, railway station, or street on OpenStreetMap',
            icon: Icons.add_location_alt_outlined,
            onTap: _openMapPicker,
            trailing: Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ),
        ),
        if (places.places.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Saved places',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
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
                    onTap: () => _reviewPlace(
                      PlaceResult(
                        name: places.places[i].placeName,
                        displayAddress: places.places[i].address,
                        latitude: places.places[i].latitude,
                        longitude: places.places[i].longitude,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (search.recentSearches.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent searches',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              TextButton(
                onPressed: search.clearRecent,
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Card(
            child: Column(
              children: [
                for (int i = 0; i < search.recentSearches.length; i++) ...[
                  if (i > 0) Divider(color: scheme.outline),
                  DestinationTile(
                    title: search.recentSearches[i].name,
                    subtitle: search.recentSearches[i].displayAddress,
                    icon: Icons.history_rounded,
                    onTap: () => _reviewPlace(search.recentSearches[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
