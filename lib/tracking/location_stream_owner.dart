import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'location_settings_factory.dart';
import 'tracking_counters.dart';

/// Owns one Geolocator stream in the current isolate.
/// Create this only in the platform owner:
/// Android TaskHandler, or the iOS tracking manager.
class LocationStreamOwner {
  LocationStreamOwner({required this.onLocation, this.onError});

  final Future<void> Function(Position position) onLocation;
  final void Function(Object error)? onError;

  StreamSubscription<Position>? _subscription;
  bool _starting = false;
  int _generation = 0;

  bool get isListening => _subscription != null;

  Future<void> start() async {
    if (_subscription != null || _starting) {
      return;
    }
    _starting = true;
    final generation = _generation;
    try {
      TrackingCounters.instance.addStreamStart();
      final subscription =
          Geolocator.getPositionStream(
            locationSettings: trackingLocationSettings(),
          ).listen(
            (position) async {
              TrackingCounters.instance.addLocationCallback();
              await onLocation(position);
            },
            onError: (Object error) => onError?.call(error),
            cancelOnError: false,
          );
      if (generation != _generation) {
        await subscription.cancel();
        unawaited(TrackingCounters.instance.recordEvent('stream_cancelled'));
        return;
      }
      _subscription = subscription;
      unawaited(TrackingCounters.instance.recordEvent('stream_started'));
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    _generation += 1;
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    if (subscription != null) {
      unawaited(TrackingCounters.instance.recordEvent('stream_cancelled'));
    }
  }
}
