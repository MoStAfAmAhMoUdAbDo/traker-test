import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// iOS only. Keep [LocationAccuracy.high] for the first iPhone test.
/// Switch to [LocationAccuracy.medium] for the next test.
const LocationAccuracy iosTrackingAccuracy = LocationAccuracy.high;

LocationSettings trackingLocationSettings() {
  if (!kIsWeb && Platform.isAndroid) {
    return AndroidSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0,
      intervalDuration: const Duration(seconds: 60),
    );
  }

  if (!kIsWeb && Platform.isIOS) {
    return AppleSettings(
      accuracy: iosTrackingAccuracy,
      distanceFilter: 0,
      activityType: ActivityType.other,
      allowBackgroundLocationUpdates: true,
      pauseLocationUpdatesAutomatically: false,
      showBackgroundLocationIndicator: true,
    );
  }

  return const LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 0,
  );
}
