import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../models/place_result.dart';
import '../../providers/location_provider.dart';
import '../../providers/search_provider.dart';
import '../../widgets/map_view_widget.dart';

/// Allows the user to select any stop or landmark directly on OpenStreetMap.
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, this.initialPoint});

  final LatLng? initialPoint;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final MapController _mapController = MapController();
  LatLng? _selectedPoint;
  PlaceResult? _resolvedPlace;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    final current = context.read<LocationProvider>().currentSample;
    _selectedPoint = widget.initialPoint ??
        (current != null
            ? LatLng(current.latitude, current.longitude)
            : const LatLng(AppConfig.defaultLatitude, AppConfig.defaultLongitude));
    if (widget.initialPoint != null) {
      _resolvePoint(widget.initialPoint!);
    }
  }

  Future<void> _resolvePoint(LatLng point) async {
    setState(() {
      _selectedPoint = point;
      _resolving = true;
    });
    final place = await context
        .read<SearchProvider>()
        .reverseGeocodePoint(point.latitude, point.longitude);
    if (!mounted) return;
    setState(() {
      _resolvedPlace = place;
      _resolving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final location = context.watch<LocationProvider>();
    final currentLatLng = location.currentSample != null
        ? LatLng(location.currentSample!.latitude, location.currentSample!.longitude)
        : null;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pick destination on map')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Icon(Icons.touch_app_outlined, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tap anywhere on the map to pin your stop or landmark.',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: StopMateMapView(
                mapController: _mapController,
                currentLocation: currentLatLng,
                destinationLocation: _resolvedPlace != null ? _selectedPoint : null,
                initialCenter: _selectedPoint,
                initialZoom: 14,
                onTapMap: _resolvePoint,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(top: BorderSide(color: scheme.outline)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_resolving)
                    const Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('Looking up stop address...'),
                      ],
                    )
                  else if (_resolvedPlace != null) ...[
                    Text(
                      _resolvedPlace!.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _resolvedPlace!.displayAddress,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ] else
                    Text(
                      'No destination pinned yet. Tap the map above.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: (_resolvedPlace != null && !_resolving)
                        ? () => Navigator.of(context).pop(_resolvedPlace)
                        : null,
                    child: const Text('Use this destination'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
