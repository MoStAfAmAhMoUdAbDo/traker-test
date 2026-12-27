import 'package:geolocator/geolocator.dart';

class PermissionSnapshot {
  const PermissionSnapshot({
    required this.locationServicesOn,
    required this.location,
    required this.notificationGranted,
    required this.notificationPermanentlyDenied,
    required this.batteryOptimizationIgnored,
    required this.isAndroid,
  });

  factory PermissionSnapshot.unknown() {
    return const PermissionSnapshot(
      locationServicesOn: false,
      location: LocationPermission.unableToDetermine,
      notificationGranted: false,
      notificationPermanentlyDenied: false,
      batteryOptimizationIgnored: true,
      isAndroid: false,
    );
  }

  final bool locationServicesOn;
  final LocationPermission location;
  final bool notificationGranted;
  final bool notificationPermanentlyDenied;
  final bool batteryOptimizationIgnored;
  final bool isAndroid;

  bool get foregroundGranted =>
      location == LocationPermission.always ||
      location == LocationPermission.whileInUse;

  bool get backgroundGranted => location == LocationPermission.always;

  bool get locationPermanentlyDenied =>
      location == LocationPermission.deniedForever;

  bool get requiredGranted =>
      locationServicesOn && backgroundGranted && notificationGranted;
}
