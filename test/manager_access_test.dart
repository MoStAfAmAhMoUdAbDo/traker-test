import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:traking_bacground_app_test/app/app_shell.dart';
import 'package:traking_bacground_app_test/core/storage/secure_session_store.dart';
import 'package:traking_bacground_app_test/core/theme/app_theme.dart';
import 'package:traking_bacground_app_test/features/auth/auth_api.dart';
import 'package:traking_bacground_app_test/features/auth/auth_controller.dart';
import 'package:traking_bacground_app_test/features/auth/auth_session.dart';
import 'package:traking_bacground_app_test/features/auth/profile_api.dart';
import 'package:traking_bacground_app_test/features/dashboard/dashboard_screen.dart';
import 'package:traking_bacground_app_test/features/map/live_map_screen.dart';
import 'package:traking_bacground_app_test/features/map/team_position.dart';
import 'package:traking_bacground_app_test/features/map/team_positions_api.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';
import 'package:traking_bacground_app_test/tracking/location_tracking_manager.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController({required this.manager, AuthSession? session})
    : _sessionOverride = session;

  final bool manager;
  final AuthSession? _sessionOverride;

  @override
  bool get isManager => manager;

  @override
  AuthSession? get session => _sessionOverride ?? super.session;

  @override
  bool get isLoggedIn => _sessionOverride != null || super.isLoggedIn;
}

class _FakeTeamApi extends TeamPositionsApi {
  _FakeTeamApi({this.positions = const []});

  final List<TeamPosition> positions;
  int calls = 0;

  @override
  Future<List<TeamPosition>> fetch({
    required String token,
    required String companyId,
  }) async {
    calls += 1;
    return positions;
  }
}

class _EmptyRepository extends LocationRepository {
  @override
  Future<List<LocationRecord>> allRecords() async => const [];
}

class _MemoryStore extends SecureSessionStore {
  _MemoryStore({this.storedIsManager});

  final bool? storedIsManager;

  @override
  Future<String?> readToken() async => 'token';

  @override
  Future<String?> readRefreshToken() async => 'refresh';

  @override
  Future<String?> readUserId() async => 'user-1';

  @override
  Future<String?> readCompanyId() async => 'company-1';

  @override
  Future<String?> readName() async => 'Sam';

  @override
  Future<String?> readEmail() async => 'sam@example.com';

  @override
  Future<bool> readIsManager() async => storedIsManager == true;

  @override
  Future<void> saveSession({
    required String token,
    required String refreshToken,
    required String userId,
    required String companyId,
    required String name,
    required String email,
    required bool isManager,
  }) async {}
}

class _SilentProfileApi extends ProfileApi {
  @override
  Future<EmployeeProfile?> fetch({
    required String token,
    required String companyId,
  }) async {
    return null;
  }
}

AuthSession _session({required bool isManager}) {
  return AuthSession(
    token: 'token',
    refreshToken: 'refresh',
    userId: 'user-1',
    companyId: 'company-1',
    name: 'Sam',
    email: 'sam@example.com',
    isManager: isManager,
  );
}

void main() {
  test('IsManager is true only when the login value is boolean true', () {
    expect(parseIsManager(true), isTrue);
    expect(parseIsManager(false), isFalse);
    expect(parseIsManager(null), isFalse);
    expect(parseIsManager('true'), isFalse);
  });

  test('restore treats missing IsManager as employee', () async {
    final auth = AuthController(
      store: _MemoryStore(),
      profileApi: _SilentProfileApi(),
    );

    await auth.restore();

    expect(auth.isLoggedIn, isTrue);
    expect(auth.isManager, isFalse);
  });

  test('restore keeps a persisted manager session', () async {
    final auth = AuthController(
      store: _MemoryStore(storedIsManager: true),
      profileApi: _SilentProfileApi(),
    );

    await auth.restore();

    expect(auth.isManager, isTrue);
  });

  testWidgets('employee dashboard hides team live map and keeps tracking', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DashboardScreen(
          tracking: LocationTrackingManager(),
          auth: _FakeAuthController(manager: false),
          onOpenMap: () {},
          onOpenSettings: () {},
        ),
      ),
    );

    expect(find.text('Employee Dashboard'), findsOneWidget);
    expect(find.text('Start tracking'), findsOneWidget);
    expect(find.text('Stop tracking'), findsOneWidget);
    expect(find.text('Open team live map'), findsNothing);
    expect(find.text('Open live map'), findsNothing);
  });

  testWidgets('manager dashboard shows team live map action', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DashboardScreen(
          tracking: LocationTrackingManager(),
          auth: _FakeAuthController(manager: true),
          onOpenMap: () {},
          onOpenSettings: () {},
        ),
      ),
    );

    expect(find.text('Manager Dashboard'), findsOneWidget);
    expect(find.text('Open team live map'), findsOneWidget);
    expect(find.text('Start tracking'), findsOneWidget);
  });

  testWidgets('employee shell hides live map tab', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppShell(
          tracking: LocationTrackingManager(),
          auth: _FakeAuthController(manager: false),
          historyRepository: _EmptyRepository(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Live Map'), findsNothing);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Start tracking'), findsOneWidget);
  });

  testWidgets('manager shell shows live map tab', (WidgetTester tester) async {
    final api = _FakeTeamApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppShell(
          tracking: LocationTrackingManager(),
          auth: _FakeAuthController(
            manager: true,
            session: _session(isManager: true),
          ),
          teamPositionsApi: api,
          historyRepository: _EmptyRepository(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Live Map'), findsOneWidget);

    await tester.tap(find.text('Live Map'));
    await tester.pump();
    await tester.pump();

    expect(api.calls, greaterThan(0));
    expect(find.text('Team live map'), findsOneWidget);
  });

  testWidgets('non-manager live map does not call team positions', (
    WidgetTester tester,
  ) async {
    final api = _FakeTeamApi();
    var redirected = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LiveMapScreen(
          auth: _FakeAuthController(
            manager: false,
            session: _session(isManager: false),
          ),
          teamPositionsApi: api,
          onUnauthorized: () => redirected = true,
        ),
      ),
    );
    await tester.pump();

    expect(api.calls, 0);
    expect(
      find.text('Team live map is available to managers only.'),
      findsOneWidget,
    );
    expect(redirected, isFalse);
  });

  testWidgets('manager live map shows team name and last update', (
    WidgetTester tester,
  ) async {
    final api = _FakeTeamApi(
      positions: [
        TeamPosition(
          userId: 'u2',
          name: 'Nour Ali',
          nameEn: 'Nour Ali',
          latitude: 30.04,
          longitude: 31.23,
          updatedAt: DateTime(2026, 12, 27, 13, 5),
          status: 'On duty',
          customerName: '',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LiveMapScreen(
          auth: _FakeAuthController(
            manager: true,
            session: _session(isManager: true),
          ),
          teamPositionsApi: api,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(api.calls, 1);
    expect(find.text('Nour Ali'), findsOneWidget);
    expect(find.textContaining('Last update'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('manager live map refreshes team locations while active', (
    WidgetTester tester,
  ) async {
    final api = _FakeTeamApi(
      positions: [
        const TeamPosition(
          userId: 'u2',
          name: 'Nour Ali',
          nameEn: 'Nour Ali',
          latitude: 30.04,
          longitude: 31.23,
          updatedAt: null,
          status: '',
          customerName: '',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LiveMapScreen(
          auth: _FakeAuthController(
            manager: true,
            session: _session(isManager: true),
          ),
          teamPositionsApi: api,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(api.calls, 1);

    await tester.pump(const Duration(seconds: 20));
    await tester.pump();
    expect(api.calls, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 40));
    expect(api.calls, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(api.calls, 3);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
