class LocationRecord {
  const LocationRecord({
    this.id,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.recordedAt,
    required this.pendingSync,
  });

  final int? id;
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime recordedAt;
  final bool pendingSync;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'recorded_at_ms': recordedAt.millisecondsSinceEpoch,
      'pending_sync': pendingSync ? 1 : 0,
    };
  }

  factory LocationRecord.fromMap(Map<String, Object?> map) {
    return LocationRecord(
      id: map['id'] as int?,
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      accuracy: (map['accuracy'] as num).toDouble(),
      recordedAt: DateTime.fromMillisecondsSinceEpoch(
        map['recorded_at_ms'] as int,
      ),
      pendingSync: (map['pending_sync'] as int) == 1,
    );
  }
}
