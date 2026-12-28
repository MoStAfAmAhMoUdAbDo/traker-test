import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traking_bacground_app_test/core/theme/app_theme.dart';
import 'package:traking_bacground_app_test/features/auth/auth_controller.dart';
import 'package:traking_bacground_app_test/features/onboarding/onboarding_store.dart';
import 'package:traking_bacground_app_test/features/onboarding/permission_onboarding_screen.dart';
import 'package:traking_bacground_app_test/features/onboarding/permission_service.dart';
import 'package:traking_bacground_app_test/features/onboarding/permission_snapshot.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';
import 'package:traking_bacground_app_test/tracking/location_tracking_manager.dart';

class _FakeAuthController extends AuthController {}

class _FakeStore extends OnboardingStore {
  bool seen = false;

  @override
  Future<bool> batteryGuidanceSeen() async => seen;

  @override
  Future<void> markBatteryGuidanceSeen() async {
    seen = true;
  }
}

class _FakeRepository extends LocationRepository {
  @override
  Future<LocationRecord?> latest() async => null;

  @override
  Future<int> pendingCount() async => 0;

  @override
  Future<int> totalCount() async => 0;
}

class _FakePermissionService extends PermissionService {
  _FakePermissionService(this.snapshot)
    : super(isAndroid: snapshot.isAndroid, isIOS: !snapshot.isAndroid);

  PermissionSnapshot snapshot;
  int foregroundRequests = 0;
  int backgroundRequests = 0;
  int notificationRequests = 0;

  @override
  Future<PermissionSnapshot> read() async => snapshot;

  @override
  Future<PermissionSnapshot> requestForegroundLocation() async {
    foregroundRequests += 1;
    return snapshot;
  }

  @override
  Future<PermissionSnapshot> requestBackgroundLocation() async {
    backgroundRequests += 1;
    return snapshot;
  }

  @override
  Future<PermissionSnapshot> requestNotificationPermission() async {
    notificationRequests += 1;
    return snapshot;
  }
}

LocationTrackingManager _manager(_FakePermissionService service) {
  return LocationTrackingManager(
    repository: _FakeRepository(),
    permissionService: service,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('explains foreground location before requesting it', (
    WidgetTester tester,
  ) async {
    final service = _FakePermissionService(
      const PermissionSnapshot(
        locationServicesOn: true,
        location: LocationPermission.denied,
        notificationGranted: false,
        notificationPermanentlyDenied: false,
        batteryOptimizationIgnored: false,
        isAndroid: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PermissionOnboardingScreen(
          tracking: _manager(service),
          auth: _FakeAuthController(),
          permissionService: service,
          store: _FakeStore(),
          onFinished: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Allow location access'), findsOneWidget);
    expect(find.text('Continue and allow location'), findsOneWidget);
    expect(service.foregroundRequests, 0);

    await tester.tap(find.text('Continue and allow location'));
    await tester.pumpAndSettle();

    expect(service.foregroundRequests, 1);
    expect(find.text('Location permission was not granted.'), findsOneWidget);
  });

  testWidgets(
    'permanently denied location opens settings instead of requesting',
    (WidgetTester tester) async {
      final service = _FakePermissionService(
        const PermissionSnapshot(
          locationServicesOn: true,
          location: LocationPermission.deniedForever,
          notificationGranted: true,
          notificationPermanentlyDenied: false,
          batteryOptimizationIgnored: true,
          isAndroid: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: PermissionOnboardingScreen(
            tracking: _manager(service),
            auth: _FakeAuthController(),
            permissionService: service,
            store: _FakeStore(),
            onFinished: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Open system settings'), findsOneWidget);
      expect(find.text('Continue and allow location'), findsNothing);
      expect(service.foregroundRequests, 0);
    },
  );

  testWidgets('battery guidance can be skipped', (WidgetTester tester) async {
    var finished = false;
    final store = _FakeStore();
    final service = _FakePermissionService(
      const PermissionSnapshot(
        locationServicesOn: true,
        location: LocationPermission.always,
        notificationGranted: true,
        notificationPermanentlyDenied: false,
        batteryOptimizationIgnored: false,
        isAndroid: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PermissionOnboardingScreen(
          tracking: _manager(service),
          auth: _FakeAuthController(),
          permissionService: service,
          store: store,
          onFinished: () async {
            finished = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Battery guidance'), findsOneWidget);
    expect(find.text('Continue to dashboard'), findsOneWidget);

    await tester.tap(find.text('Continue to dashboard'));
    await tester.pumpAndSettle();

    expect(store.seen, isTrue);
    expect(finished, isTrue);
  });

  testWidgets('iOS skips battery guidance after location is allowed', (
    WidgetTester tester,
  ) async {
    var finished = false;
    final service = _FakePermissionService(
      const PermissionSnapshot(
        locationServicesOn: true,
        location: LocationPermission.always,
        notificationGranted: true,
        notificationPermanentlyDenied: false,
        batteryOptimizationIgnored: true,
        isAndroid: false,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PermissionOnboardingScreen(
          tracking: _manager(service),
          auth: _FakeAuthController(),
          permissionService: service,
          store: _FakeStore(),
          onFinished: () async {
            finished = true;
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Battery guidance'), findsNothing);
    expect(find.text('Allow unrestricted battery use'), findsNothing);
    expect(finished, isTrue);
  });
}
