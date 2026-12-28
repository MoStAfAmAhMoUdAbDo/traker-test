import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../tracking/location_tracking_manager.dart';
import '../auth/auth_controller.dart';
import 'onboarding_store.dart';
import 'permission_service.dart';
import 'permission_snapshot.dart';

enum _OnboardingStep {
  locationServices,
  foreground,
  background,
  notification,
  battery,
}

class PermissionOnboardingScreen extends StatefulWidget {
  const PermissionOnboardingScreen({
    super.key,
    required this.tracking,
    required this.auth,
    required this.onFinished,
    this.permissionService,
    this.store,
  });

  final LocationTrackingManager tracking;
  final AuthController auth;
  final Future<void> Function() onFinished;
  final PermissionService? permissionService;
  final OnboardingStore? store;

  @override
  State<PermissionOnboardingScreen> createState() =>
      _PermissionOnboardingScreenState();
}

class _PermissionOnboardingScreenState extends State<PermissionOnboardingScreen>
    with WidgetsBindingObserver {
  late final PermissionService _service;
  late final OnboardingStore _store;
  PermissionSnapshot _snapshot = PermissionSnapshot.unknown();
  bool _batterySeen = false;
  bool _busy = false;
  bool _loading = true;
  bool _finishing = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _service = widget.permissionService ?? PermissionService();
    _store = widget.store ?? OnboardingStore();
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reload();
    }
  }

  Future<void> _reload() async {
    final snapshot = await _service.read();
    final batterySeen = await _store.batteryGuidanceSeen();
    if (!mounted) {
      return;
    }
    setState(() {
      _snapshot = snapshot;
      _batterySeen = batterySeen;
      _loading = false;
    });
    await widget.tracking.refreshStatus();
  }

  _OnboardingStep get _step {
    if (!_snapshot.locationServicesOn) {
      return _OnboardingStep.locationServices;
    }
    if (!_snapshot.foregroundGranted) {
      return _OnboardingStep.foreground;
    }
    if (!_snapshot.backgroundGranted) {
      return _OnboardingStep.background;
    }
    if (_snapshot.isAndroid && !_snapshot.notificationGranted) {
      return _OnboardingStep.notification;
    }
    if (_snapshot.isAndroid) {
      return _OnboardingStep.battery;
    }
    return _OnboardingStep.background;
  }

  bool get _readyToFinish =>
      _snapshot.requiredGranted && (!_snapshot.isAndroid || _batterySeen);

  Future<void> _run(Future<PermissionSnapshot> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final snapshot = await action();
      if (!mounted) {
        return;
      }
      setState(() => _snapshot = snapshot);
      await widget.tracking.refreshStatus();
      _explainIfStillBlocked(snapshot);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _explainIfStillBlocked(PermissionSnapshot snapshot) {
    switch (_stepFor(snapshot)) {
      case _OnboardingStep.locationServices:
        _message = 'Location services are still off.';
      case _OnboardingStep.foreground:
        _message = snapshot.locationPermanentlyDenied
            ? 'Location is blocked. Open system settings and allow location access.'
            : 'Location permission was not granted.';
      case _OnboardingStep.background:
        _message = 'Background location is still off. Choose Allow all the time so tracking can continue when the app is minimized or the screen is locked.';
      case _OnboardingStep.notification:
        _message = snapshot.notificationPermanentlyDenied
            ? 'Notifications are blocked. Open system settings and allow notifications.'
            : 'Notification permission was not granted.';
      case _OnboardingStep.battery:
        _message = null;
    }
    setState(() {});
  }

  _OnboardingStep _stepFor(PermissionSnapshot snapshot) {
    if (!snapshot.locationServicesOn) {
      return _OnboardingStep.locationServices;
    }
    if (!snapshot.foregroundGranted) {
      return _OnboardingStep.foreground;
    }
    if (!snapshot.backgroundGranted) {
      return _OnboardingStep.background;
    }
    if (snapshot.isAndroid && !snapshot.notificationGranted) {
      return _OnboardingStep.notification;
    }
    if (snapshot.isAndroid) {
      return _OnboardingStep.battery;
    }
    return _OnboardingStep.background;
  }

  Future<void> _finishBatteryStep() async {
    if (_finishing) {
      return;
    }
    _finishing = true;
    await _store.markBatteryGuidanceSeen();
    await widget.onFinished();
  }

  Future<void> _continueIfReady() async {
    if (_finishing) {
      return;
    }
    if (_readyToFinish) {
      _finishing = true;
      await widget.onFinished();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_readyToFinish) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _continueIfReady();
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final step = _step;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Permission setup'),
        actions: [
          TextButton(
            onPressed: () async {
              await widget.tracking.stop();
              await widget.auth.logout();
            },
            child: const Text(
              'Sign out',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Giroz needs a few permissions before tracking can start.',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Each permission is explained first. Nothing is requested until you continue.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _title(step),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _body(step),
                  style: const TextStyle(color: AppColors.muted),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _message!,
                    style: const TextStyle(color: AppColors.warning),
                  ),
                ],
                const SizedBox(height: 16),
                ..._actions(step),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _title(_OnboardingStep step) {
    switch (step) {
      case _OnboardingStep.locationServices:
        return 'Turn on location services';
      case _OnboardingStep.foreground:
        return 'Allow location access';
      case _OnboardingStep.background:
        return 'Allow background location';
      case _OnboardingStep.notification:
        return 'Allow notifications';
      case _OnboardingStep.battery:
        return 'Battery guidance';
    }
  }

  String _body(_OnboardingStep step) {
    switch (step) {
      case _OnboardingStep.locationServices:
        return 'GPS / location services must be on so Giroz can record your position.';
      case _OnboardingStep.foreground:
        return 'Giroz records your location about once per minute while you work. Location access is required to save those points.';
      case _OnboardingStep.background:
        return 'Tracking continues when the app is minimized or the screen is locked. Choose Allow all the time. You can stop tracking at any time from the dashboard.';
      case _OnboardingStep.notification:
        return 'Android needs a visible notification while background tracking is running.';
      case _OnboardingStep.battery:
        return 'Some phones pause background work to save battery. Allowing unrestricted battery use is recommended. Tracking can still start if you skip this.';
    }
  }

  List<Widget> _actions(_OnboardingStep step) {
    if (_busy) {
      return const [Center(child: CircularProgressIndicator())];
    }

    switch (step) {
      case _OnboardingStep.locationServices:
        return [
          FilledButton(
            onPressed: () async {
              await _service.openLocationSettingsPage();
              await _reload();
            },
            child: const Text('Open location settings'),
          ),
        ];
      case _OnboardingStep.foreground:
        if (_snapshot.location == LocationPermission.deniedForever) {
          return [
            FilledButton(
              onPressed: () async {
                await _service.openAppSettingsPage();
              },
              child: const Text('Open system settings'),
            ),
          ];
        }
        return [
          FilledButton(
            onPressed: () => _run(_service.requestForegroundLocation),
            child: const Text('Continue and allow location'),
          ),
        ];
      case _OnboardingStep.background:
        return [
          FilledButton(
            onPressed: () => _run(_service.requestBackgroundLocation),
            child: const Text('Continue and allow background location'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              await _service.openAppSettingsPage();
            },
            child: const Text('Open system settings'),
          ),
        ];
      case _OnboardingStep.notification:
        if (_snapshot.notificationPermanentlyDenied) {
          return [
            FilledButton(
              onPressed: () async {
                await _service.openAppSettingsPage();
              },
              child: const Text('Open system settings'),
            ),
          ];
        }
        return [
          FilledButton(
            onPressed: () => _run(_service.requestNotificationPermission),
            child: const Text('Continue and allow notifications'),
          ),
        ];
      case _OnboardingStep.battery:
        return [
          FilledButton(
            onPressed: () async {
              await _service.requestBatteryExemption();
              final snapshot = await _service.read();
              if (mounted) {
                setState(() => _snapshot = snapshot);
              }
            },
            child: const Text('Allow unrestricted battery use'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _finishBatteryStep,
            child: const Text('Continue to dashboard'),
          ),
        ];
    }
  }
}
