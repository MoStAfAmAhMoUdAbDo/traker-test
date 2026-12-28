import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:traking_bacground_app_test/tracking/diagnostics_log.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';

class _HistoryRepository extends LocationRepository {
  _HistoryRepository(this.records);

  final List<LocationRecord> records;

  @override
  Future<List<LocationRecord>> allRecords() async => records;

  @override
  Future<int> pendingCount() async =>
      records.where((record) => record.pendingSync).length;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('girozi-diag-');
  });

  tearDown(() async {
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

  DiagnosticsLog log({
    int maxLines = diagnosticsMaxLines,
    int maxBytes = diagnosticsMaxBytes,
  }) {
    return DiagnosticsLog(
      enabled: true,
      directoryProvider: () async =>
          Directory(p.join(tempDir.path, 'tracking_diagnostics')),
      maxLines: maxLines,
      maxBytes: maxBytes,
    );
  }

  test('cumulative totals survive a restart', () async {
    final first = log();
    await first.load();
    first.totals.callbacks = 12;
    first.totals.accepted = 3;
    first.totals.sqliteSaveOk = 3;
    await first.persistTotals();

    final second = log();
    await second.load();
    expect(second.totals.callbacks, 12);
    expect(second.totals.accepted, 3);
    expect(second.totals.sqliteSaveOk, 3);
  });

  test('clear resets diagnostic totals and leaves location history', () async {
    final store = log();
    await store.load();
    store.totals.callbacks = 9;
    await store.appendEvent('start_ok');
    await store.persistTotals();
    store.totals.callbacks = 10;
    await store.persistTotals();
    final diagnosticsDirBeforeClear = Directory(
      p.join(tempDir.path, 'tracking_diagnostics'),
    );
    expect(
      await File(p.join(diagnosticsDirBeforeClear.path, 'totals.json'))
          .exists(),
      isTrue,
    );
    expect(
      await File(p.join(diagnosticsDirBeforeClear.path, 'totals.json.bak'))
          .exists(),
      isTrue,
    );

    final history = _HistoryRepository([
      LocationRecord(
        id: 1,
        latitude: 30.04,
        longitude: 31.23,
        accuracy: 8,
        recordedAt: DateTime.utc(2026, 12, 28, 12),
        pendingSync: true,
      ),
    ]);

    await store.clear();
    final diagnosticsDir = Directory(
      p.join(tempDir.path, 'tracking_diagnostics'),
    );
    expect(
      await File(p.join(diagnosticsDir.path, 'totals.json')).exists(),
      isFalse,
    );
    expect(
      await File(p.join(diagnosticsDir.path, 'totals.json.bak')).exists(),
      isFalse,
    );
    expect(
      await File(p.join(diagnosticsDir.path, 'totals.json.tmp')).exists(),
      isFalse,
    );
    final reloaded = log();
    await reloaded.load();

    expect(reloaded.totals.callbacks, 0);
    expect(await reloaded.readEvents(), isEmpty);
    expect(await history.allRecords(), hasLength(1));
    expect(await history.pendingCount(), 1);
  });

  test('line and size limits drop the oldest events', () async {
    final store = log(maxLines: 3, maxBytes: 1024 * 1024);
    await store.load();
    await store.appendEvent('one');
    await store.appendEvent('two');
    await store.appendEvent('three');
    await store.appendEvent('four');

    final events = await store.readEvents();
    expect(events, hasLength(3));
    expect(events.first, contains('two'));
    expect(events.last, contains('four'));
  });

  test('1 MB rotation keeps the newest diagnostic events', () async {
    final diagnosticsDir = Directory(
      p.join(tempDir.path, 'tracking_diagnostics'),
    );
    await diagnosticsDir.create(recursive: true);
    final file = File(p.join(diagnosticsDir.path, 'events.log'));
    final seeded = StringBuffer();
    var index = 0;
    while (seeded.length <= diagnosticsMaxBytes) {
      seeded.writeln('2026-12-28T00:00:00.000Z evt n=$index');
      index += 1;
    }
    await file.writeAsString(seeded.toString());
    expect(await file.length(), greaterThan(diagnosticsMaxBytes));

    final store = log(maxLines: 100000, maxBytes: diagnosticsMaxBytes);
    await store.load();
    await store.appendEvent('newest_marker');

    final events = await store.readEvents();
    expect(await file.length(), lessThanOrEqualTo(diagnosticsMaxBytes));
    expect(events, isNotEmpty);
    expect(events.last, contains('newest_marker'));
    expect(events.first, isNot(contains(' n=0')));
  });

  test('load recovers totals from bak when totals.json is missing', () async {
    final first = log();
    await first.load();
    first.totals.callbacks = 21;
    await first.persistTotals();
    first.totals.callbacks = 21;
    await first.persistTotals();

    final dir = Directory(p.join(tempDir.path, 'tracking_diagnostics'));
    final current = File(p.join(dir.path, 'totals.json'));
    final backup = File(p.join(dir.path, 'totals.json.bak'));
    expect(await backup.exists(), isTrue);
    await current.delete();
    expect(await current.exists(), isFalse);

    final recovered = log();
    await recovered.load();
    expect(recovered.totals.callbacks, 21);
  });

  test('load uses tmp only when json and bak are missing or invalid', () async {
    final dir = Directory(p.join(tempDir.path, 'tracking_diagnostics'));
    await dir.create(recursive: true);
    await File(p.join(dir.path, 'totals.json')).writeAsString('{bad');
    await File(p.join(dir.path, 'totals.json.bak')).writeAsString('[]');
    await File(p.join(dir.path, 'totals.json.tmp'))
        .writeAsString('{"callbacks": 8, "accepted": 2}');

    final recovered = log();
    await recovered.load();
    expect(recovered.totals.callbacks, 8);
    expect(recovered.totals.accepted, 2);
  });

  test('invalid totals.json does not replace a valid backup', () async {
    final dir = Directory(p.join(tempDir.path, 'tracking_diagnostics'));
    await dir.create(recursive: true);
    await File(p.join(dir.path, 'totals.json')).writeAsString('not-json');
    await File(p.join(dir.path, 'totals.json.bak'))
        .writeAsString('{"callbacks": 15}');

    final recovered = log();
    await recovered.load();
    expect(recovered.totals.callbacks, 15);
  });

  test('exported report omits sensitive values', () async {
    final store = log();
    await store.load();
    await store.appendEvent('upload_failed', {
      'errorType': 'DioException',
      'status': 401,
      'path': '/api/v1/tracker/location/ping',
    });
    final report = await store.exportReport(
      trackingState: 'Stopped',
      pendingRecords: 1,
    );

    expect(report, contains('upload_failed'));
    expect(report, contains('status=401'));
    expect(report, isNot(contains('Bearer')));
    expect(report, isNot(contains('password')));
    expect(report, isNot(contains('Authorization')));
    expect(report, isNot(contains('30.04')));
    expect(report, isNot(contains('31.23')));
    expect(report, isNot(contains('lat=')));
    expect(report, isNot(contains('lng=')));
    expect(report, isNot(contains('token=')));
  });

  test('disabled log writes nothing', () async {
    final store = DiagnosticsLog(
      enabled: false,
      directoryProvider: () async => Directory(p.join(tempDir.path, 'off')),
    );
    await store.load();
    store.totals.callbacks = 4;
    await store.persistTotals();
    await store.appendEvent('minute');
    expect(await Directory(p.join(tempDir.path, 'off')).exists(), isFalse);
  });
}
