import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path/path.dart' as p;
import 'package:traking_bacground_app_test/tracking/diagnostics_log.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_recorder.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';
import 'package:traking_bacground_app_test/tracking/tracking_counters.dart';

class _DelayedRepository extends LocationRepository {
  Completer<void>? gate;
  int saveCount = 0;

  @override
  Future<DateTime?> lastRecordedAt() async {
    final pending = gate;
    if (pending != null) {
      await pending.future;
    }
    return null;
  }

  @override
  Future<void> saveAccepted({
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime recordedAt,
  }) async {
    saveCount += 1;
  }

  @override
  Future<LocationRecord?> latest() async => null;
}

Position _position() {
  return Position(
    longitude: 31.2,
    latitude: 30.0,
    timestamp: DateTime(2026, 12, 28, 12),
    accuracy: 8,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('girozi-life-');
    TrackingCounters.instance.debugUseLog(
      DiagnosticsLog(
        enabled: true,
        directoryProvider: () async =>
            Directory(p.join(tempDir.path, 'tracking_diagnostics')),
      ),
    );
    await TrackingCounters.instance.initialize();
  });

  tearDown(() async {
    TrackingCounters.instance.debugUseLog(DiagnosticsLog.instance);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    for (var attempt = 0; attempt < 10; attempt++) {
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'pause during save records rejection and writes no later record',
    () async {
      final repository = _DelayedRepository()..gate = Completer<void>();
      final recorder = LocationRecorder(repository: repository);

      final pending = recorder.recordIfAccepted(_position());
      recorder.pause();
      repository.gate!.complete();
      expect(await pending, isFalse);
      expect(repository.saveCount, 0);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      final events = await TrackingCounters.instance.recentEvents();
      expect(
        events.any((line) => line.contains('save_rejected_paused')),
        isTrue,
      );
      expect(events.any((line) => line.contains('save_completed')), isFalse);

      expect(await recorder.recordIfAccepted(_position()), isFalse);
      expect(repository.saveCount, 0);
    },
  );

  test('successful save is counted after the repository confirms it', () async {
    final repository = _DelayedRepository();
    final recorder = LocationRecorder(repository: repository);

    expect(await recorder.recordIfAccepted(_position()), isTrue);
    expect(repository.saveCount, 1);
    expect(TrackingCounters.instance.totals.accepted, 1);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    final events = await TrackingCounters.instance.recentEvents();
    expect(events.any((line) => line.contains('save_started')), isTrue);
    expect(events.any((line) => line.contains('save_completed')), isTrue);
  });
}
