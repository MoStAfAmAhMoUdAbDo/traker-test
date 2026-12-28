import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../tracking/diagnostics_config.dart';
import '../../tracking/location_tracking_manager.dart';
import '../auth/auth_controller.dart';
import 'tracking_diagnostics_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.tracking,
    required this.auth,
    required this.onLoggedOut,
  });

  final LocationTrackingManager tracking;
  final AuthController auth;
  final Future<void> Function() onLoggedOut;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([tracking, auth]),
      builder: (context, _) {
        final state = tracking.state;
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Account',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(auth.displayName),
                    if (auth.displayEmail.isNotEmpty)
                      Text(
                        auth.displayEmail,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tracking',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      label: 'Status',
                      value: state.isActive ? 'On' : 'Off',
                    ),
                    _InfoRow(label: 'Permission', value: state.permissionLabel),
                    const _InfoRow(
                      label: 'Recording',
                      value: 'About once per minute, high accuracy',
                    ),
                    const _InfoRow(label: 'App version', value: '1.0.0'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => tracking.openFixSettings(),
                      child: const Text('Open system settings'),
                    ),
                    if (diagnosticsActive) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  TrackingDiagnosticsScreen(tracking: tracking),
                            ),
                          );
                        },
                        child: const Text('Tracking diagnostics'),
                      ),
                    ],
                    if (state.showBatteryHelp &&
                        tracking.permissions.isAndroid) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () =>
                            tracking.requestIgnoreBatteryOptimizations(),
                        child: const Text('Allow unrestricted battery use'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const AppCard(
                child: Text(
                  'Tracking can pause if the app is force-stopped. On iPhone, open the app again after a force-quit to resume.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: onLoggedOut,
                child: const Text('Sign out'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
