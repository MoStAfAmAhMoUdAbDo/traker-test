import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:traking_bacground_app_test/tracking/diagnostics_log.dart';
import 'package:traking_bacground_app_test/tracking/tracking_counters.dart';

void main() {
  late Directory tempDir;
  late DiagnosticsLog log;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('girozi-counters-');
    log = DiagnosticsLog(
      enabled: true,
      directoryProvider: () async =>
          Directory(p.join(tempDir.path, 'tracking_diagnostics')),
    );
    TrackingCounters.instance.debugUseLog(log);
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

  test('callbacks are counted without one event per callback', () async {
    TrackingCounters.instance.addLocationCallback();
    TrackingCounters.instance.addLocationCallback();
    TrackingCounters.instance.addLocationCallback();
    await TrackingCounters.instance.flush();

    expect(TrackingCounters.instance.totals.callbacks, 3);
    final events = await TrackingCounters.instance.recentEvents();
    expect(events.where((line) => line.contains(' minute ')), hasLength(1));
    expect(events, hasLength(1));
    expect(events.single, contains('callbacks=3'));
  });

  test(
    'minute flush resets minute counters and keeps cumulative totals',
    () async {
      TrackingCounters.instance.addLocationCallback();
      TrackingCounters.instance.addAccepted();
      await TrackingCounters.instance.flush();

      expect(TrackingCounters.instance.minuteCallbacks, 0);
      expect(TrackingCounters.instance.minuteAccepted, 0);
      expect(TrackingCounters.instance.totals.callbacks, 1);
      expect(TrackingCounters.instance.totals.accepted, 1);
    },
  );

  test('hooks stay inactive when diagnostics are off', () async {
    final disabledLog = DiagnosticsLog(
      enabled: false,
      directoryProvider: () async =>
          Directory(p.join(tempDir.path, 'tracking_diagnostics_off')),
    );
    TrackingCounters.instance.debugUseLog(disabledLog);
    TrackingCounters.instance.addLocationCallback();
    TrackingCounters.instance.addSqliteSaveSuccess();
    await TrackingCounters.instance.recordEvent('start_ok');

    expect(TrackingCounters.instance.minuteCallbacks, 0);
    expect(await disabledLog.readEvents(), isEmpty);
  });
}
