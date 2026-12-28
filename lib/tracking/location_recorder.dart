import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'location_repository.dart';
import 'location_throttle.dart';
import 'tracking_counters.dart';

class LocationRecorder {
  LocationRecorder({LocationRepository? repository, LocationThrottle? throttle})
    : _repository = repository ?? LocationRepository(),
      _throttle = throttle ?? const LocationThrottle();

  final LocationRepository _repository;
  final LocationThrottle _throttle;
  bool _saving = false;
  bool _accepting = true;

  // Only used to skip early updates without a database read.
  DateTime? _cachedLastAcceptedAt;

  void pause() {
    _accepting = false;
  }

  void resume() {
    _accepting = true;
  }

  Future<bool> recordIfAccepted(Position position) async {
    if (!_accepting || _saving) {
      return false;
    }

    final now = DateTime.now();
    final cached = _cachedLastAcceptedAt;
    if (cached != null &&
        !now.isBefore(cached) &&
        !_throttle.shouldAccept(now: now, lastAcceptedAt: cached)) {
      return false;
    }

    _saving = true;
    final seq = TrackingCounters.instance.nextSaveSeq();
    try {
      final lastAcceptedAt = await _repository.lastRecordedAt();
      _cachedLastAcceptedAt = lastAcceptedAt;
      if (!_accepting) {
        unawaited(
          TrackingCounters.instance.recordEvent('save_rejected_paused', {
            'seq': seq,
          }),
        );
        return false;
      }
      if (!_throttle.shouldAccept(now: now, lastAcceptedAt: lastAcceptedAt)) {
        return false;
      }
      if (!_accepting) {
        unawaited(
          TrackingCounters.instance.recordEvent('save_rejected_paused', {
            'seq': seq,
          }),
        );
        return false;
      }

      unawaited(
        TrackingCounters.instance.recordEvent('save_started', {'seq': seq}),
      );
      await _repository.saveAccepted(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        recordedAt: now,
      );
      _cachedLastAcceptedAt = now;
      TrackingCounters.instance.addAccepted();
      unawaited(
        TrackingCounters.instance.recordEvent('save_completed', {'seq': seq}),
      );
      return true;
    } catch (error) {
      unawaited(
        TrackingCounters.instance.recordEvent('save_failed', {
          'seq': seq,
          'errorType': error.runtimeType.toString(),
        }),
      );
      // Leave lastRecordedAt unchanged so the next accepted fix can retry.
      return false;
    } finally {
      _saving = false;
    }
  }
}
