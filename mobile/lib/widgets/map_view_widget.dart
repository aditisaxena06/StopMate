import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/config/app_config.dart';

/// Interactive OpenStreetMap view showing current location, destination,
/// and route polyline (with honest fallback when route data is unavailable).
class StopMateMapView extends StatelessWidget {
  const StopMateMapView({
    super.key,
    this.mapController,
    this.currentLocation,
    this.destinationLocation,
    this.routePoints = const [],
    this.isApproximateRoute = false,
    this.initialCenter,
    this.initialZoom = 13.5,
    this.onTapMap,
    this.interactive = true,
  });

  final MapController? mapController;
  final LatLng? currentLocation;
  final LatLng? destinationLocation;
  final List<LatLng> routePoints;
  final bool isApproximateRoute;
  final LatLng? initialCenter;
  final double initialZoom;
  final void Function(LatLng point)? onTapMap;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final center = initialCenter ??
        destinationLocation ??
        currentLocation ??
        const LatLng(AppConfig.defaultLatitude, AppConfig.defaultLongitude);

    final effectivePolyline = routePoints.isNotEmpty
        ? routePoints
        : (currentLocation != null && destinationLocation != null
            ? [currentLocation!, destinationLocation!]
            : <LatLng>[]);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: initialZoom,
              interactionOptions: InteractionOptions(
                flags: interactive
                    ? InteractiveFlag.all & ~InteractiveFlag.rotate
                    : InteractiveFlag.none,
              ),
              onTap: onTapMap == null ? null : (_, point) => onTapMap!(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.stopmate.stopmate',
              ),
              if (effectivePolyline.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: effectivePolyline,
                      strokeWidth: isApproximateRoute || routePoints.isEmpty ? 3.5 : 4.5,
                      color: isApproximateRoute || routePoints.isEmpty
                          ? scheme.tertiary
                          : scheme.secondary,
                      pattern: isApproximateRoute || routePoints.isEmpty
                          ? const StrokePattern.dotted()
                          : const StrokePattern.solid(),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  if (currentLocation != null)
                    Marker(
                      point: currentLocation!,
                      width: 26,
                      height: 26,
                      child: Container(
                        decoration: BoxDecoration(
                          color: scheme.secondary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  if (destinationLocation != null)
                    Marker(
                      point: destinationLocation!,
                      width: 38,
                      height: 38,
                      alignment: Alignment.topCenter,
                      child: Icon(
                        Icons.location_on_rounded,
                        size: 38,
                        color: scheme.error,
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '© OpenStreetMap',
                style: TextStyle(
                  fontSize: 10,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
