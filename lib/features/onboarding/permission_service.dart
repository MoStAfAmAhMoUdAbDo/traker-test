import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' hide ServiceStatus;

import 'permission_snapshot.dart';

class PermissionService {
  PermissionService({bool? isAndroid, bool? isIOS})
    : isAndroid = isAndroid ?? (!kIsWeb && Platform.isAndroid),
      isIOS = isIOS ?? (!kIsWeb && Platform.isIOS);

  final bool isAndroid;
  final bool isIOS;

  Future<PermissionSnapshot> read() async {
    final servicesOn = await Geolocator.isLocationServiceEnabled();
    final location = await Geolocator.checkPermission();

    var notificationGranted = true;
    var notificationPermanentlyDenied = false;
    if (isAndroid) {
      final notification = await Permission.notification.status;
      notificationGranted =
          notification.isGranted ||
          notification.isLimited ||
          notification.isProvisional;
      notificationPermanentlyDenied = notification.isPermanentlyDenied;
    }

    var batteryOptimizationIgnored = true;
    if (isAndroid) {
      batteryOptimizationIgnored =
          await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    }

    return PermissionSnapshot(
      locationServicesOn: servicesOn,
      location: location,
      notificationGranted: notificationGranted,
      notificationPermanentlyDenied: notificationPermanentlyDenied,
      batteryOptimizationIgnored: batteryOptimizationIgnored,
      isAndroid: isAndroid,
    );
  }

  Future<PermissionSnapshot> requestForegroundLocation() async {
    final current = await read();
    if (!current.locationServicesOn ||
        current.foregroundGranted ||
        current.locationPermanentlyDenied) {
      return current;
    }
    await Geolocator.requestPermission();
    return read();
  }

  Future<PermissionSnapshot> requestBackgroundLocation() async {
    final current = await read();
    if (!current.foregroundGranted ||
        current.backgroundGranted ||
        current.locationPermanentlyDenied) {
      return current;
    }
    await Permission.locationAlways.request();
    return read();
  }

  Future<PermissionSnapshot> requestNotificationPermission() async {
    final current = await read();
    if (!isAndroid ||
        current.notificationGranted ||
        current.notificationPermanentlyDenied) {
      return current;
    }
    await Permission.notification.request();
    return read();
  }

  Future<void> openAppSettingsPage() => openAppSettings();

  Future<void> openLocationSettingsPage() => Geolocator.openLocationSettings();

  Future<void> requestBatteryExemption() async {
    if (isAndroid) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }
}
