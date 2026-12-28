import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:traking_bacground_app_test/core/theme/app_theme.dart';
import 'package:traking_bacground_app_test/features/auth/auth_controller.dart';
import 'package:traking_bacground_app_test/features/settings/settings_screen.dart';
import 'package:traking_bacground_app_test/features/settings/tracking_diagnostics_screen.dart';
import 'package:traking_bacground_app_test/tracking/location_tracking_manager.dart';

class _FakeAuthController extends AuthController {}

void main() {
  testWidgets('settings hide diagnostics when the flag is off', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: SettingsScreen(
          tracking: LocationTrackingManager(),
          auth: _FakeAuthController(),
          onLoggedOut: () async {},
        ),
      ),
    );

    expect(find.text('Tracking diagnostics'), findsNothing);
  });

  testWidgets('diagnostics screen stays unavailable when disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TrackingDiagnosticsScreen(tracking: LocationTrackingManager()),
      ),
    );

    expect(find.text('Diagnostics are unavailable.'), findsOneWidget);
    expect(find.text('Copy Report'), findsNothing);
  });
}
