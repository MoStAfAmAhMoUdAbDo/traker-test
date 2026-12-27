import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'location_settings_factory.dart';

/// Owns one Geolocator stream in the current isolate.
/// Create this only in the platform owner:
/// Android TaskHandler, or the iOS tracking manager.
class LocationStreamOwner {
  LocationStreamOwner({required this.onLocation, this.onError});

  final Future<void> Function(Position position) onLocation;
  final void Function(Object error)? onError;

  StreamSubscription<Position>? _subscription;
  bool _starting = false;

  bool get isListening => _subscription != null;

  Future<void> start() async {
    if (_subscription != null || _starting) {
      return;
    }
    _starting = true;
    try {
      _subscription =
          Geolocator.getPositionStream(
            locationSettings: trackingLocationSettings(),
          ).listen(
            (position) async {
              await onLocation(position);
            },
            onError: (Object error) => onError?.call(error),
            cancelOnError: false,
          );
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }
}
