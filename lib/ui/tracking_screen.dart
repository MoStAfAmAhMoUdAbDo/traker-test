import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:material_ui/material_ui.dart';

import '../tracking/location_tracking_manager.dart';
import '../tracking/tracking_ui_state.dart';

class TrackingPage extends StatefulWidget {
  const TrackingPage({super.key, this.manager});

  final LocationTrackingManager? manager;

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage> {
  late final LocationTrackingManager _manager;

  @override
  void initState() {
    super.initState();
    _manager = widget.manager ?? LocationTrackingManager.instance;
    _manager.addListener(_onChanged);
  }

  @override
  void dispose() {
    _manager.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return WithForegroundTask(
      child: TrackingScreen(
        state: _manager.state,
        onStart: () => _manager.start(),
        onStop: _manager.stop,
        onFixPermissions: _manager.openFixSettings,
        onAllowBackground: _manager.requestBackgroundPermission,
        onIgnoreBatteryOptimizations:
            _manager.requestIgnoreBatteryOptimizations,
      ),
    );
  }
}

class TrackingScreen extends StatelessWidget {
  const TrackingScreen({
    super.key,
    required this.state,
    required this.onStart,
    required this.onStop,
    required this.onFixPermissions,
    required this.onAllowBackground,
    required this.onIgnoreBatteryOptimizations,
  });

  final TrackingUiState state;
  final Future<void> Function() onStart;
  final Future<void> Function() onStop;
  final Future<void> Function() onFixPermissions;
  final Future<void> Function() onAllowBackground;
  final Future<void> Function() onIgnoreBatteryOptimizations;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Location tracking')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Status: ${state.statusLabel}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text('Permissions: ${state.permissionLabel}'),
          if (state.permissionHelp.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(state.permissionHelp),
          ],
          const SizedBox(height: 8),
          Text('Last recorded: ${state.lastRecordedLabel}'),
          Text('Waiting to sync: ${state.pendingCount}'),
          if (state.errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              state.errorMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (state.showPreciseLocationHelp) ...[
            const SizedBox(height: 12),
            const Text(
              'Precise Location is off. Enable Precise Location in system settings so recorded points stay accurate.',
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              FilledButton(
                onPressed: state.isBusy || state.isActive ? null : onStart,
                child: const Text('Start'),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: state.isBusy || !state.isActive ? null : onStop,
                child: const Text('Stop'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: onFixPermissions,
            child: const Text('Open settings to fix permissions'),
          ),
          if (state.showBackgroundDisclosure) ...[
            const Divider(height: 32),
            const Text(
              'Background location disclosure',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'This app records your location about once per minute, including when the app is minimized, behind another app, or the screen is locked. Records are stored on this device until they can sync. You can stop tracking at any time with the Stop button.',
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onAllowBackground,
              child: const Text('Continue and allow background location'),
            ),
          ],
          if (state.showBatteryHelp) ...[
            const Divider(height: 32),
            const Text(
              'Battery optimization',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Ask Android to exempt this app from battery optimization so tracking is less likely to be paused. Xiaomi: Settings > Apps > Manage apps > this app > Battery saver > No restrictions. Huawei: Settings > Apps > this app > Battery > Launch > Manage manually and enable Auto-launch, Secondary launch, and Run in background. Oppo: Settings > Battery > App battery management > this app > Allow background activity. Samsung: Settings > Apps > this app > Battery > Unrestricted.',
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onIgnoreBatteryOptimizations,
              child: const Text('Request battery optimization exemption'),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Tracking can pause if you force-stop or force-quit the app. iOS does not restart tracking after a force-quit until you open the app again.',
          ),
          const Text(
            'No Giroz API is configured in this prototype, so saved records stay pending on the device.',
          ),
        ],
      ),
    );
  }
}
