enum JourneyStatus {
  active,
  paused,
  completed,
  cancelled;

  static JourneyStatus fromString(String value) {
    return JourneyStatus.values.firstWhere(
      (e) => e.name == value.toLowerCase(),
      orElse: () => JourneyStatus.cancelled,
    );
  }
}

class Journey {
  const Journey({
    required this.id,
    required this.originName,
    required this.originLat,
    required this.originLon,
    required this.destinationName,
    required this.destinationAddress,
    required this.destinationLat,
    required this.destinationLon,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.initialDistanceMeters,
    this.alert10Sent = false,
    this.alert5Sent = false,
    this.alert2Sent = false,
    this.arrivalSent = false,
  });

  final int id;
  final String originName;
  final double originLat;
  final double originLon;
  final String destinationName;
  final String destinationAddress;
  final double destinationLat;
  final double destinationLon;
  final JourneyStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final double? initialDistanceMeters;

  // Persisted alert flags prevent duplicate alerts across app restarts or GPS jitter.
  final bool alert10Sent;
  final bool alert5Sent;
  final bool alert2Sent;
  final bool arrivalSent;

  bool get isOngoing =>
      status == JourneyStatus.active || status == JourneyStatus.paused;

  Duration get duration {
    final end = endedAt ?? DateTime.now().toUtc();
    final diff = end.difference(startedAt.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  factory Journey.fromJson(Map<String, dynamic> json) {
    return Journey(
      id: json['id'] as int,
      originName: json['origin_name'] as String,
      originLat: (json['origin_lat'] as num).toDouble(),
      originLon: (json['origin_lon'] as num).toDouble(),
      destinationName: json['destination_name'] as String,
      destinationAddress: (json['destination_address'] as String?) ?? '',
      destinationLat: (json['destination_lat'] as num).toDouble(),
      destinationLon: (json['destination_lon'] as num).toDouble(),
      status: JourneyStatus.fromString(json['status'] as String),
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: json['ended_at'] != null
          ? DateTime.parse(json['ended_at'] as String)
          : null,
      initialDistanceMeters: (json['initial_distance_meters'] as num?)?.toDouble(),
      alert10Sent: (json['alert_10_sent'] as bool?) ?? false,
      alert5Sent: (json['alert_5_sent'] as bool?) ?? false,
      alert2Sent: (json['alert_2_sent'] as bool?) ?? false,
      arrivalSent: (json['arrival_sent'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'origin_name': originName,
      'origin_lat': originLat,
      'origin_lon': originLon,
      'destination_name': destinationName,
      'destination_address': destinationAddress,
      'destination_lat': destinationLat,
      'destination_lon': destinationLon,
      'status': status.name,
      'started_at': startedAt.toIso8601String(),
      'ended_at': endedAt?.toIso8601String(),
      'initial_distance_meters': initialDistanceMeters,
      'alert_10_sent': alert10Sent,
      'alert_5_sent': alert5Sent,
      'alert_2_sent': alert2Sent,
      'arrival_sent': arrivalSent,
    };
  }

  Journey copyWith({
    int? id,
    String? originName,
    double? originLat,
    double? originLon,
    String? destinationName,
    String? destinationAddress,
    double? destinationLat,
    double? destinationLon,
    JourneyStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    double? initialDistanceMeters,
    bool? alert10Sent,
    bool? alert5Sent,
    bool? alert2Sent,
    bool? arrivalSent,
  }) {
    return Journey(
      id: id ?? this.id,
      originName: originName ?? this.originName,
      originLat: originLat ?? this.originLat,
      originLon: originLon ?? this.originLon,
      destinationName: destinationName ?? this.destinationName,
      destinationAddress: destinationAddress ?? this.destinationAddress,
      destinationLat: destinationLat ?? this.destinationLat,
      destinationLon: destinationLon ?? this.destinationLon,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      initialDistanceMeters:
          initialDistanceMeters ?? this.initialDistanceMeters,
      alert10Sent: alert10Sent ?? this.alert10Sent,
      alert5Sent: alert5Sent ?? this.alert5Sent,
      alert2Sent: alert2Sent ?? this.alert2Sent,
      arrivalSent: arrivalSent ?? this.arrivalSent,
    );
  }
}
