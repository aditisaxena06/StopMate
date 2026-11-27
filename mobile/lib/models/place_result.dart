/// Represents a geocoded place selected via Nominatim or picked on the map.
class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.displayAddress,
    required this.latitude,
    required this.longitude,
    this.category,
  });

  final String name;
  final String displayAddress;
  final double latitude;
  final double longitude;
  final String? category;

  factory PlaceResult.fromNominatim(Map<String, dynamic> json) {
    final displayName = (json['display_name'] as String?)?.trim() ?? 'Selected location';
    final explicitName = (json['name'] as String?)?.trim();
    final parts = displayName.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final primaryName = (explicitName != null && explicitName.isNotEmpty)
        ? explicitName
        : (parts.isNotEmpty ? parts.first : 'Selected location');
    final address = parts.length > 1 ? parts.skip(1).take(4).join(', ') : displayName;

    return PlaceResult(
      name: primaryName,
      displayAddress: address,
      latitude: double.parse(json['lat'].toString()),
      longitude: double.parse(json['lon'].toString()),
      category: json['type'] as String?,
    );
  }

  factory PlaceResult.fromJson(Map<String, dynamic> json) {
    return PlaceResult(
      name: json['name'] as String,
      displayAddress: json['display_address'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      category: json['category'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'display_address': displayAddress,
      'latitude': latitude,
      'longitude': longitude,
      'category': category,
    };
  }
}
