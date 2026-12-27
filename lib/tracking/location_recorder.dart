import 'package:geolocator/geolocator.dart';

import 'location_repository.dart';
import 'location_throttle.dart';

class LocationRecorder {
  LocationRecorder({LocationRepository? repository, LocationThrottle? throttle})
    : _repository = repository ?? LocationRepository(),
      _throttle = throttle ?? const LocationThrottle();

  final LocationRepository _repository;
  final LocationThrottle _throttle;
  bool _saving = false;

  Future<bool> recordIfAccepted(Position position) async {
    if (_saving) {
      return false;
    }

    final now = DateTime.now();
    final lastAcceptedAt = await _repository.lastRecordedAt();
    if (!_throttle.shouldAccept(now: now, lastAcceptedAt: lastAcceptedAt)) {
      return false;
    }

    _saving = true;
    try {
      await _repository.saveAccepted(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        recordedAt: now,
      );
      return true;
    } catch (_) {
      // Leave lastRecordedAt unchanged so the next accepted fix can retry.
      return false;
    } finally {
      _saving = false;
    }
  }
}
