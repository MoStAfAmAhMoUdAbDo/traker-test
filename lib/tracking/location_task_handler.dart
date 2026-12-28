import 'dart:async';
import 'dart:ui';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

import 'location_recorder.dart';
import 'location_stream_owner.dart';
import 'location_sync_service.dart';
import 'tracking_session_store.dart';

@pragma('vm:entry-point')
void startLocationTask() {
  FlutterForegroundTask.setTaskHandler(LocationTaskHandler());
}

class LocationTaskHandler extends TaskHandler {
  StreamSubscription<ServiceStatus>? _serviceStatusSubscription;
  final LocationRecorder _recorder = LocationRecorder();
  final LocationSyncService _sync = LocationSyncService();
  final TrackingSessionStore _sessionStore = TrackingSessionStore();
  late final LocationStreamOwner _streamOwner = LocationStreamOwner(
    onLocation: _onLocation,
    onError: (Object error) {
      FlutterForegroundTask.sendDataToMain({
        'type': 'stream_error',
        'message': 'Location updates paused unexpectedly.',
      });
    },
  );

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    DartPluginRegistrant.ensureInitialized();

    _recorder.resume();
    final sessionActive = await _sessionStore.isActive();
    if (!sessionActive) {
      _recorder.pause();
      await FlutterForegroundTask.stopService();
      return;
    }

    _serviceStatusSubscription ??= Geolocator.getServiceStatusStream().listen((
      status,
    ) async {
      if (status == ServiceStatus.disabled) {
        await _streamOwner.stop();
        FlutterForegroundTask.sendDataToMain({'type': 'location_services_off'});
        await FlutterForegroundTask.updateService(
          notificationText: 'Location services are off',
        );
        return;
      }

      await _startStream();
      FlutterForegroundTask.sendDataToMain({'type': 'location_services_on'});
    });

    await _startStream();
    unawaited(_syncAndNotify());
  }

  Future<void> _startStream() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      FlutterForegroundTask.sendDataToMain({'type': 'location_services_off'});
      return;
    }
    await _streamOwner.start();
  }

  Future<void> _onLocation(Position position) async {
    final saved = await _recorder.recordIfAccepted(position);
    if (!saved) {
      return;
    }
    await FlutterForegroundTask.updateService(
      notificationText: 'Last recorded ${DateTime.now().toLocal()}',
    );
    FlutterForegroundTask.sendDataToMain({'type': 'location_saved'});
    await _syncAndNotify();
  }

  Future<void> _syncAndNotify({bool force = false}) async {
    final synced = await _sync.syncPending(force: force);
    if (synced) {
      FlutterForegroundTask.sendDataToMain({'type': 'location_synced'});
    }
  }

  @override
  void onReceiveData(Object data) {
    if (data is! Map) {
      return;
    }
    if (data['type'] == 'resume_stream') {
      _startStream();
    } else if (data['type'] == 'sync_pending') {
      _syncAndNotify(force: true);
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Tracking is driven by the geolocator stream, not a timer.
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _recorder.pause();
    await _streamOwner.stop();
    await _serviceStatusSubscription?.cancel();
    _serviceStatusSubscription = null;
  }
}
