class SavedDestination {
  const SavedDestination({
    required this.id,
    required this.label,
    required this.placeName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
  });

  final int id;
  final String label;
  final String placeName;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime createdAt;

  factory SavedDestination.fromJson(Map<String, dynamic> json) {
    return SavedDestination(
      id: json['id'] as int,
      label: json['label'] as String,
      placeName: json['place_name'] as String,
      address: json['address'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'place_name': placeName,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'created_at': createdAt.toIso8601String(),
    };
  }

  SavedDestination copyWith({
    int? id,
    String? label,
    String? placeName,
    String? address,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
  }) {
    return SavedDestination(
      id: id ?? this.id,
      label: label ?? this.label,
      placeName: placeName ?? this.placeName,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
