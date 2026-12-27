import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:traking_bacground_app_test/core/theme/app_theme.dart';
import 'package:traking_bacground_app_test/features/auth/auth_controller.dart';
import 'package:traking_bacground_app_test/features/auth/login_screen.dart';
import 'package:traking_bacground_app_test/features/dashboard/dashboard_screen.dart';
import 'package:traking_bacground_app_test/features/history/history_screen.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';
import 'package:traking_bacground_app_test/tracking/location_tracking_manager.dart';
import 'package:traking_bacground_app_test/tracking/tracking_ui_state.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController();
}

class _FakeRepository extends LocationRepository {
  _FakeRepository(this.records);

  final List<LocationRecord> records;

  @override
  Future<List<LocationRecord>> allRecords() async => records;
}

void main() {
  testWidgets('login screen asks for company, username, and password', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LoginScreen(controller: _FakeAuthController()),
      ),
    );

    expect(find.text('Giroz'), findsOneWidget);
    expect(find.text('Company name'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('dashboard shows real tracking counts and start control', (
    WidgetTester tester,
  ) async {
    final tracking = LocationTrackingManager();
    final auth = _FakeAuthController();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DashboardScreen(
          tracking: tracking,
          auth: auth,
          onOpenMap: () {},
          onOpenSettings: () {},
        ),
      ),
    );

    expect(find.text('Tracking is off'), findsOneWidget);
    expect(find.text('Start tracking'), findsOneWidget);
    expect(find.text('Recorded'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
    expect(find.text('No location has been recorded yet.'), findsOneWidget);
    expect(find.text('Employee Dashboard'), findsOneWidget);
    expect(find.text('Open team live map'), findsNothing);
  });

  testWidgets('history shows local records and pending status', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: HistoryScreen(
          tracking: LocationTrackingManager(),
          repository: _FakeRepository([
            LocationRecord(
              latitude: 30.04442,
              longitude: 31.235712,
              accuracy: 8.4,
              recordedAt: DateTime(2026, 12, 27, 10, 15),
              pendingSync: true,
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pending'), findsOneWidget);
    expect(find.textContaining('30.044420'), findsOneWidget);
    expect(find.text('Accuracy  8.4 m'), findsOneWidget);
  });

  test('initial tracking state starts with zero counts', () {
    final state = TrackingUiState.initial();
    expect(state.totalCount, 0);
    expect(state.pendingCount, 0);
    expect(state.syncedCount, 0);
    expect(state.latestLatitude, isNull);
    expect(state.latestAccuracy, isNull);
  });
}
