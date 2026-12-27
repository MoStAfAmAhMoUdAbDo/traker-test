/// Accepts a location only when at least [minInterval] has passed since the
/// last accepted fix. Stationary users are still recorded because distance is
/// not used as a filter.
class LocationThrottle {
  const LocationThrottle({this.minInterval = const Duration(seconds: 55)});

  final Duration minInterval;

  bool shouldAccept({
    required DateTime now,
    required DateTime? lastAcceptedAt,
  }) {
    if (lastAcceptedAt == null) {
      return true;
    }
    return now.difference(lastAcceptedAt) >= minInterval;
  }
}
