import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_formatters.dart';
import '../../core/utils/geo_utils.dart';
import '../../core/utils/validators.dart';
import '../../models/place_result.dart';
import '../../providers/journey_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/places_provider.dart';
import '../../providers/search_provider.dart';
import '../../services/eta_alert_engine.dart';
import '../../widgets/map_view_widget.dart';
import '../../widgets/status_banner.dart';

/// Displays destination details, distance preview, save option, and Start Journey action.
class DestinationReviewSheet extends StatefulWidget {
  const DestinationReviewSheet({
    super.key,
    required this.place,
    this.onJourneyStarted,
  });

  final PlaceResult place;
  final VoidCallback? onJourneyStarted;

  static Future<void> show(
    BuildContext context, {
    required PlaceResult place,
    VoidCallback? onJourneyStarted,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DestinationReviewSheet(
        place: place,
        onJourneyStarted: onJourneyStarted,
      ),
    );
  }

  @override
  State<DestinationReviewSheet> createState() => _DestinationReviewSheetState();
}

class _DestinationReviewSheetState extends State<DestinationReviewSheet> {
  String? _localError;
  bool _savingPlace = false;

  Future<void> _saveDestination() async {
    final labelController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final chosenLabel = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save destination'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: labelController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Custom name',
              hintText: 'Home, College, Office...',
            ),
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
                Navigator.of(ctx).pop(labelController.text.trim());
              }
            },
            style: FilledButton.styleFrom(minimumSize: const Size(88, 42)),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (chosenLabel == null || !mounted) return;
    setState(() => _savingPlace = true);
    final places = context.read<PlacesProvider>();
    final ok = await places.savePlace(
      label: chosenLabel,
      placeName: widget.place.name,
      address: widget.place.displayAddress,
      latitude: widget.place.latitude,
      longitude: widget.place.longitude,
    );
    if (!mounted) return;
    setState(() => _savingPlace = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved as "$chosenLabel"')),
      );
    } else {
      setState(() => _localError = places.error ?? 'Could not save destination.');
    }
  }

  Future<void> _startJourney() async {
    setState(() => _localError = null);
    final location = context.read<LocationProvider>();
    final journeyProvider = context.read<JourneyProvider>();
    final searchProvider = context.read<SearchProvider>();

    if (journeyProvider.hasOngoingJourney) {
      setState(() {
        _localError =
            'You already have an active journey. End it before starting another.';
      });
      return;
    }

    GpsSample? origin = location.currentSample;
    if (origin == null) {
      await location.refreshStatusAndLocation(requestIfNeeded: true);
      origin = location.currentSample;
    }

    if (origin == null) {
      setState(() {
        _localError = location.error ??
            'Current GPS location is required to start tracking.';
      });
      return;
    }

    await searchProvider.recordRecentSelection(widget.place);
    final originLabel = location.currentPlace?.name ?? 'Current location';
    final started = await journeyProvider.startJourney(
      destination: widget.place,
      originSample: origin,
      originName: originLabel,
    );

    if (!mounted) return;
    if (started) {
      Navigator.of(context).pop();
      widget.onJourneyStarted?.call();
    } else {
      setState(() {
        _localError = journeyProvider.error ?? 'Unable to start journey.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = context.watch<LocationProvider>();
    final journeyProvider = context.watch<JourneyProvider>();
    final scheme = Theme.of(context).colorScheme;

    final current = location.currentSample;
    final currentLatLng =
        current != null ? LatLng(current.latitude, current.longitude) : null;
    final destLatLng = LatLng(widget.place.latitude, widget.place.longitude);

    final directMeters = current != null
        ? GeoUtils.haversineMeters(
            current.latitude,
            current.longitude,
            widget.place.latitude,
            widget.place.longitude,
          )
        : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.place.name,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.place.displayAddress,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 14,
              height: 1.35,
            ),
          ),
          if (directMeters != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.straighten_rounded, size: 17, color: scheme.secondary),
                const SizedBox(width: 6),
                Text(
                  'Approx. ${Formatters.distance(directMeters)} straight-line distance',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.secondary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 170,
            child: StopMateMapView(
              currentLocation: currentLatLng,
              destinationLocation: destLatLng,
              initialCenter: destLatLng,
              initialZoom: 13.5,
              interactive: false,
            ),
          ),
          if (_localError != null) ...[
            const SizedBox(height: 12),
            StatusBanner(tone: BannerTone.error, message: _localError!),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: _savingPlace ? null : _saveDestination,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 19),
                  label: const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: journeyProvider.loading ? null : _startJourney,
                  icon: journeyProvider.loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start journey'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
