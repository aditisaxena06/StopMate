import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/utils/validators.dart';
import '../../models/place_result.dart';
import '../../models/saved_destination.dart';
import '../../providers/places_provider.dart';
import '../../widgets/destination_tile.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/status_banner.dart';
import '../search/destination_review_sheet.dart';
import '../search/destination_search_screen.dart';

class SavedPlacesScreen extends StatelessWidget {
  const SavedPlacesScreen({
    super.key,
    required this.onJourneyStarted,
  });

  final VoidCallback onJourneyStarted;

  Future<void> _renamePlace(
    BuildContext context,
    SavedDestination destination,
  ) async {
    final controller = TextEditingController(text: destination.label);
    final formKey = GlobalKey<FormState>();

    final newLabel = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename saved stop'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Custom label'),
            validator: (v) => Validators.validateName(v, field: 'Label'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(controller.text.trim());
              }
            },
            style: FilledButton.styleFrom(minimumSize: const Size(88, 42)),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newLabel != null && context.mounted) {
      await context.read<PlacesProvider>().renamePlace(destination.id, newLabel);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    SavedDestination destination,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove saved stop?'),
        content: Text('Remove "${destination.label}" from your saved places?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(88, 42),
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      await context.read<PlacesProvider>().removePlace(destination.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PlacesProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved places'),
        actions: [
          IconButton(
            tooltip: 'Add destination',
            icon: const Icon(Icons.add_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DestinationSearchScreen(
                    onJourneyStarted: onJourneyStarted,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: provider.loadPlaces,
        child: provider.loading && provider.places.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : provider.places.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 60),
                      EmptyStateView(
                        icon: Icons.bookmark_border_rounded,
                        title: 'No saved destinations',
                        subtitle:
                            'Search for Home, Office, or College and tap Save to access them in one tap.',
                        actionLabel: 'Find a stop',
                        onAction: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DestinationSearchScreen(
                                onJourneyStarted: onJourneyStarted,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      if (provider.error != null) ...[
                        StatusBanner(
                          tone: BannerTone.error,
                          message: provider.error!,
                        ),
                        const SizedBox(height: 12),
                      ],
                      Card(
                        child: Column(
                          children: [
                            for (int i = 0; i < provider.places.length; i++) ...[
                              if (i > 0) Divider(color: scheme.outline),
                              DestinationTile(
                                title: provider.places[i].label,
                                subtitle:
                                    '${provider.places[i].placeName} • ${provider.places[i].address}',
                                icon: Icons.bookmark_outline_rounded,
                                onTap: () => DestinationReviewSheet.show(
                                  context,
                                  place: PlaceResult(
                                    name: provider.places[i].placeName,
                                    displayAddress: provider.places[i].address,
                                    latitude: provider.places[i].latitude,
                                    longitude: provider.places[i].longitude,
                                  ),
                                  onJourneyStarted: onJourneyStarted,
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (action) {
                                    final item = provider.places[i];
                                    if (action == 'rename') {
                                      _renamePlace(context, item);
                                    } else if (action == 'delete') {
                                      _confirmDelete(context, item);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'rename',
                                      child: Text('Rename'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Remove'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
