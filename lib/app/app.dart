import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/login_screen.dart';
import '../features/onboarding/onboarding_store.dart';
import '../features/onboarding/permission_onboarding_screen.dart';
import '../tracking/location_tracking_manager.dart';
import '../tracking/tracking_counters.dart';
import 'app_shell.dart';

class GirozApp extends StatefulWidget {
  const GirozApp({super.key, this.auth, this.tracking, this.onboardingStore});

  final AuthController? auth;
  final LocationTrackingManager? tracking;
  final OnboardingStore? onboardingStore;

  @override
  State<GirozApp> createState() => _GirozAppState();
}

class _GirozAppState extends State<GirozApp> with WidgetsBindingObserver {
  late final AuthController _auth;
  late final LocationTrackingManager _tracking;
  late final OnboardingStore _onboardingStore;
  bool _trackingReady = false;
  bool _showOnboarding = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth = widget.auth ?? AuthController.instance;
    _tracking = widget.tracking ?? LocationTrackingManager.instance;
    _onboardingStore = widget.onboardingStore ?? OnboardingStore();
    _auth.addListener(_onAuthChanged);
    _tracking.addListener(_onTrackingChanged);
    _prepareTracking();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_onAuthChanged);
    _tracking.removeListener(_onTrackingChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(TrackingCounters.instance.persistNow());
    }
    if (state == AppLifecycleState.resumed && _auth.isLoggedIn) {
      unawaited(TrackingCounters.instance.noteMissingIntervalIfNeeded());
      _prepareTracking();
    }
  }

  void _onAuthChanged() {
    _prepareTracking();
    if (mounted) {
      setState(() {});
    }
  }

  void _onTrackingChanged() {
    if (!_auth.isLoggedIn || !_trackingReady) {
      return;
    }
    if (!_tracking.hasRequiredPermissions && !_showOnboarding && mounted) {
      setState(() => _showOnboarding = true);
    }
  }

  Future<void> _prepareTracking() async {
    if (!_auth.isLoggedIn) {
      if (mounted) {
        setState(() {
          _trackingReady = false;
          _showOnboarding = false;
        });
      } else {
        _trackingReady = false;
        _showOnboarding = false;
      }
      return;
    }

    await _tracking.initialize();
    await _tracking.refreshStatus();
    final batterySeen = await _onboardingStore.batteryGuidanceSeen();
    final needsOnboarding =
        !_tracking.hasRequiredPermissions ||
        (_tracking.permissions.isAndroid && !batterySeen);

    if (!needsOnboarding) {
      await _tracking.restoreActiveSession();
    }

    if (mounted) {
      setState(() {
        _trackingReady = true;
        _showOnboarding = needsOnboarding;
      });
    }
  }

  Future<void> _finishOnboarding() async {
    await _tracking.refreshStatus();
    if (!_tracking.hasRequiredPermissions) {
      if (mounted) {
        setState(() => _showOnboarding = true);
      }
      return;
    }
    await _tracking.restoreActiveSession();
    if (mounted) {
      setState(() => _showOnboarding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (!_auth.isReady) {
      home = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (!_auth.isLoggedIn) {
      home = LoginScreen(controller: _auth);
    } else if (!_trackingReady) {
      home = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (_showOnboarding) {
      home = PermissionOnboardingScreen(
        tracking: _tracking,
        auth: _auth,
        store: _onboardingStore,
        onFinished: _finishOnboarding,
      );
    } else {
      home = AppShell(tracking: _tracking, auth: _auth);
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Giroz',
      theme: AppTheme.light(),
      home: home,
    );
  }
}
