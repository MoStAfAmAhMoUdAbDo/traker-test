import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:traking_bacground_app_test/features/onboarding/permission_snapshot.dart';

void main() {
  test('dashboard requires services, always location, and notifications', () {
    const ready = PermissionSnapshot(
      locationServicesOn: true,
      location: LocationPermission.always,
      notificationGranted: true,
      notificationPermanentlyDenied: false,
      batteryOptimizationIgnored: false,
      isAndroid: true,
    );
    const whileInUse = PermissionSnapshot(
      locationServicesOn: true,
      location: LocationPermission.whileInUse,
      notificationGranted: true,
      notificationPermanentlyDenied: false,
      batteryOptimizationIgnored: true,
      isAndroid: true,
    );

    expect(ready.requiredGranted, isTrue);
    expect(whileInUse.requiredGranted, isFalse);
    expect(ready.batteryOptimizationIgnored, isFalse);
  });
}
