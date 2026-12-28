import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

import '../core/formatters/app_date_format.dart';
import '../features/onboarding/permission_service.dart';
import '../features/onboarding/permission_snapshot.dart';
import 'location_recorder.dart';
import 'location_repository.dart';
import 'location_settings_factory.dart';
import 'location_stream_owner.dart';
import 'location_sync_service.dart';
import 'location_task_handler.dart';
import 'tracking_counters.dart';
import 'tracking_session_store.dart';
import 'tracking_ui_state.dart';

class LocationTrackingManager extends ChangeNotifier {
  LocationTrackingManager({
    LocationRepository? repository,
    TrackingSessionStore? sessionStore,
    LocationRecorder? recorder,
    PermissionService? permissionService,
    LocationSyncService? syncService,
  }) : _repository = repository ?? LocationRepository(),
       _sessionStore = sessionStore ?? TrackingSessionStore(),
       _recorder = recorder ?? LocationRecorder(),
       _permissionService = permissionService ?? PermissionService(),
       _syncService = syncService ?? LocationSyncService();

  static final LocationTrackingManager instance = LocationTrackingManager();

  final LocationRepository _repository;
  final TrackingSessionStore _sessionStore;
  final LocationRecorder _recorder;
  final PermissionService _permissionService;
  final LocationSyncService _syncService;

  TrackingUiState _state = TrackingUiState.initial();
  TrackingUiState get state => _state;

  PermissionSnapshot _permissions = PermissionSnapshot.unknown();
  PermissionSnapshot get permissions => _permissions;
  bool get hasRequiredPermissions => _permissions.requiredGranted;

  late final LocationStreamOwner _iosStream = LocationStreamOwner(
    onLocation: _onIosLocation,
    onError: (Object error) {
      _setState(
        _state.copyWith(
          errorMessage: 'Location updates paused unexpectedly. Tracking will retry when possible.',
        ),
      );
    },
  );
  StreamSubscription<ServiceStatus>? _serviceStatusSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _starting = false;
  bool _initialized = false;
  bool _handlingIosLocation = false;
  int _startGeneration = 0;

  bool get _appInBackground {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden ||
        lifecycle == AppLifecycleState.detached;
  }

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;
  bool get _isIOS => !kIsWeb && Platform.isIOS;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    if (_isAndroid) {
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'location_tracking',
          channelName: 'Location tracking',
          channelDescription:
              'Shown while Giroz is recording location about once per minute.',
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(
          showNotification: false,
          playSound: false,
        ),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.nothing(),
          autoRunOnBoot: true,
          autoRunOnMyPackageReplaced: true,
          allowWakeLock: true,
          allowAutoRestart: true,
          stopWithTask: false,
        ),
      );
      FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    }

    _serviceStatusSubscription = Geolocator.getServiceStatusStream().listen(
      _onServiceStatus,
    );
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      _onConnectivityChanged,
    );

    if (_isIOS) {
      await TrackingCounters.instance.initialize();
    }

    await refreshStatus();
  }

  Future<void> restoreActiveSession() async {
    await refreshStatus();
    if (!hasRequiredPermissions) {
      return;
    }
    final sessionActive = await _sessionStore.isActive();
    if (sessionActive) {
      await start();
    }
  }

  Future<void> start() async {
    if (_starting || _state.isActive) {
      return;
    }
    _starting = true;
    final generation = _startGeneration;
    _setState(_state.copyWith(isBusy: true, clearError: true));
    unawaited(TrackingCounters.instance.recordEvent('start_requested'));

    try {
      final ready = await _verifyReadyToTrack();
      if (generation != _startGeneration) {
        await _abortStart();
        return;
      }
      if (!ready) {
        await _sessionStore.setActive(false);
        unawaited(TrackingCounters.instance.recordEvent('start_blocked'));
        await refreshStatus();
        return;
      }

      _recorder.resume();
      await _sessionStore.setActive(true);
      if (generation != _startGeneration) {
        await _abortStart();
        return;
      }

      if (_isAndroid) {
        await _startAndroidService();
        if (generation != _startGeneration) {
          await _abortStart();
          return;
        }
        FlutterForegroundTask.sendDataToTask({'type': 'sync_pending'});
      } else {
        await _startIosStream();
        if (generation != _startGeneration) {
          await _abortStart();
          return;
        }
        unawaited(_syncAndRefresh());
      }

      unawaited(TrackingCounters.instance.markTrackingStarted());
      unawaited(TrackingCounters.instance.recordEvent('start_ok'));
      await refreshStatus();
    } catch (error) {
      TrackingCounters.instance.addStartFailure();
      unawaited(
        TrackingCounters.instance.recordEvent('start_failed', {
          'errorType': error.runtimeType.toString(),
        }),
      );
      await _abortStart();
      _setState(
        _state.copyWith(
          isActive: false,
          isBusy: false,
          statusLabel: 'Stopped',
          errorMessage: 'Tracking could not start. Please try again.',
        ),
      );
    } finally {
      _starting = false;
      _setState(_state.copyWith(isBusy: false));
    }
  }

  Future<void> stop() async {
    _startGeneration += 1;
    unawaited(TrackingCounters.instance.recordEvent('stop_requested'));
    _recorder.pause();
    await _sessionStore.setActive(false);
    await _stopIosStream();
    if (_isAndroid && await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
    unawaited(_syncService.syncPending(force: true));
    unawaited(TrackingCounters.instance.recordEvent('tracking_stopped'));
    await refreshStatus();
  }

  Future<void> _abortStart() async {
    _recorder.pause();
    await _sessionStore.setActive(false);
    await _stopIosStream();
    if (_isAndroid && await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  Future<void> requestBackgroundPermission() async {
    await _permissionService.requestBackgroundLocation();
    await refreshStatus();
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    await _permissionService.requestBatteryExemption();
    await refreshStatus();
  }

  Future<void> openFixSettings() async {
    await _permissionService.openAppSettingsPage();
  }

  Future<void> refreshStatus() async {
    _permissions = await _permissionService.read();
    final permission = _permissions.location;
    final servicesOn = _permissions.locationServicesOn;
    LocationAccuracyStatus? accuracyStatus;
    if (_isIOS) {
      accuracyStatus = await Geolocator.getLocationAccuracy();
    }

    final latest = await _repository.latest();
    final lastRecordedAt = latest?.recordedAt;
    final pendingCount = await _repository.pendingCount();
    final totalCount = await _repository.totalCount();
    final androidRunning = _isAndroid
        ? await FlutterForegroundTask.isRunningService
        : false;
    final iosStreaming = _iosStream.isListening;
    final sessionActive = await _sessionStore.isActive();

    final permissionGranted =
        permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
    final isActive =
        sessionActive &&
        permissionGranted &&
        servicesOn &&
        ((_isAndroid && androidRunning) || (!_isAndroid && iosStreaming));

    String statusLabel = 'Stopped';
    if (isActive) {
      statusLabel = 'Active';
    } else if (!servicesOn) {
      statusLabel = 'Location services off';
    } else if (!permissionGranted) {
      statusLabel = 'Permission needed';
    } else if (sessionActive) {
      statusLabel = 'Starting';
    }

    _setState(
      _state.copyWith(
        isActive: isActive,
        statusLabel: statusLabel,
        permissionLabel: _permissionLabel(permission, servicesOn),
        permissionHelp: _permissionHelp(permission, servicesOn),
        lastRecordedLabel: lastRecordedAt == null
            ? 'None yet'
            : formatLocalDateTime(lastRecordedAt),
        pendingCount: pendingCount,
        totalCount: totalCount,
        syncedCount: totalCount - pendingCount,
        latestLatitude: latest?.latitude,
        latestLongitude: latest?.longitude,
        latestAccuracy: latest?.accuracy,
        clearLatestLocation: latest == null,
        showPreciseLocationHelp:
            accuracyStatus == LocationAccuracyStatus.reduced,
        showBatteryHelp: _isAndroid && !_permissions.batteryOptimizationIgnored,
        showBackgroundDisclosure: false,
      ),
    );
  }

  Future<bool> _verifyReadyToTrack() async {
    await refreshStatus();
    if (!_permissions.locationServicesOn) {
      _setState(
        _state.copyWith(
          errorMessage: 'Turn on location services to start tracking.',
        ),
      );
      return false;
    }
    if (!_permissions.backgroundGranted) {
      _setState(
        _state.copyWith(
          errorMessage:
              'Allow location all the time before tracking can start.',
        ),
      );
      return false;
    }
    if (!_permissions.notificationGranted) {
      _setState(
        _state.copyWith(
          errorMessage: 'Notification permission is required so tracking can stay visible.',
        ),
      );
      return false;
    }

    if (!_isIOS) {
      try {
        await Geolocator.getCurrentPosition(
          locationSettings: trackingLocationSettings(),
        ).timeout(const Duration(seconds: 20));
      } on TimeoutException {
        // A slow first fix is acceptable.
      }
    }

    return true;
  }

  Future<void> _startAndroidService() async {
    if (await FlutterForegroundTask.isRunningService) {
      return;
    }

    final result = await FlutterForegroundTask.startService(
      serviceId: 2401,
      serviceTypes: const [ForegroundServiceTypes.location],
      notificationTitle: 'Location tracking active',
      notificationText: 'Recording about one location per minute',
      callback: startLocationTask,
    );

    if (result is ServiceRequestFailure) {
      throw result.error;
    }
  }

  Future<void> _startIosStream() async {
    TrackingCounters.instance.start();
    await _iosStream.start();
  }

  Future<void> _onIosLocation(Position position) async {
    if (_handlingIosLocation) {
      return;
    }
    _handlingIosLocation = true;
    try {
      final saved = await _recorder.recordIfAccepted(position);
      if (!saved) {
        return;
      }
      await _refreshIfForeground();
      unawaited(_syncAndRefresh());
    } finally {
      _handlingIosLocation = false;
    }
  }

  Future<void> _syncAndRefresh({bool force = false}) async {
    final synced = await _syncService.syncPending(force: force);
    if (synced) {
      await _refreshIfForeground();
    }
  }

  Future<void> _refreshIfForeground() async {
    // GirozApp refreshes status again when the app resumes.
    if (_appInBackground) {
      return;
    }
    await refreshStatus();
  }

  Future<void> _stopIosStream() async {
    await _iosStream.stop();
    await TrackingCounters.instance.stop();
  }

  Future<void> _onServiceStatus(ServiceStatus status) async {
    if (status == ServiceStatus.disabled) {
      await _stopIosStream();
      _setState(
        _state.copyWith(
          isActive: false,
          statusLabel: 'Location services off',
          errorMessage: 'Location services are turned off.',
        ),
      );
      return;
    }

    final sessionActive = await _sessionStore.isActive();
    if (sessionActive && hasRequiredPermissions) {
      if (_isAndroid) {
        if (!await FlutterForegroundTask.isRunningService) {
          await start();
        } else {
          FlutterForegroundTask.sendDataToTask({'type': 'resume_stream'});
        }
      } else {
        await _startIosStream();
      }
    }
    await refreshStatus();
  }

  Future<void> _onConnectivityChanged(List<ConnectivityResult> results) async {
    final offline = results.contains(ConnectivityResult.none);
    if (!offline) {
      if (_isAndroid) {
        if (await FlutterForegroundTask.isRunningService) {
          FlutterForegroundTask.sendDataToTask({'type': 'sync_pending'});
        } else {
          await _syncAndRefresh(force: true);
        }
        await refreshStatus();
      } else {
        await _syncAndRefresh(force: true);
      }
    }
  }

  void _onTaskData(Object data) {
    if (data is! Map) {
      return;
    }
    final type = data['type'];
    if (type == 'stream_error') {
      _setState(_state.copyWith(errorMessage: data['message']?.toString()));
    } else if (type == 'location_services_off') {
      _setState(
        _state.copyWith(
          isActive: false,
          statusLabel: 'Location services off',
          errorMessage: 'Location services are turned off.',
        ),
      );
    }
    refreshStatus();
  }

  String _permissionLabel(LocationPermission permission, bool servicesOn) {
    if (!servicesOn) {
      return 'Location services off';
    }
    switch (permission) {
      case LocationPermission.always:
        return 'Always allowed';
      case LocationPermission.whileInUse:
        return 'While in use only';
      case LocationPermission.denied:
        return 'Denied';
      case LocationPermission.deniedForever:
        return 'Denied forever';
      case LocationPermission.unableToDetermine:
        return 'Unknown';
    }
  }

  String _permissionHelp(LocationPermission permission, bool servicesOn) {
    if (!servicesOn) {
      return 'Turn on GPS / location services, then tracking can resume.';
    }
    if (permission == LocationPermission.deniedForever) {
      return 'Open system settings and allow location access for this app.';
    }
    if (permission == LocationPermission.denied) {
      return 'Grant location permission to start tracking.';
    }
    if (permission == LocationPermission.whileInUse) {
      return 'Allow background / Always location so recording continues when the app is minimized or the screen is locked.';
    }
    return 'Permissions look ready.';
  }

  void _setState(TrackingUiState next) {
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    _recorder.pause();
    _iosStream.stop();
    unawaited(TrackingCounters.instance.stop());
    _serviceStatusSubscription?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
