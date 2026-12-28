import 'package:flutter_test/flutter_test.dart';
import 'package:traking_bacground_app_test/core/storage/secure_session_store.dart';
import 'package:traking_bacground_app_test/tracking/location_ping_api.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';
import 'package:traking_bacground_app_test/tracking/location_sync_service.dart';

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:traking_bacground_app_test/tracking/diagnostics_log.dart';
import 'package:traking_bacground_app_test/tracking/tracking_counters.dart';

class _FakeRepository extends LocationRepository {
  _FakeRepository(this.records);

  final List<LocationRecord> records;
  final List<int> syncedIds = [];
  bool failMarkSynced = false;

  @override
  Future<List<LocationRecord>> pendingRecords() async {
    return records.where((record) => record.pendingSync).toList();
  }

  @override
  Future<void> markSynced(int id) async {
    if (failMarkSynced) {
      throw Exception('markSynced failed');
    }
    syncedIds.add(id);
    final index = records.indexWhere((record) => record.id == id);
    if (index == -1) {
      return;
    }
    final current = records[index];
    records[index] = LocationRecord(
      id: current.id,
      latitude: current.latitude,
      longitude: current.longitude,
      accuracy: current.accuracy,
      recordedAt: current.recordedAt,
      pendingSync: false,
    );
  }
}

class _FakePingApi extends LocationPingApi {
  int calls = 0;
  bool fail = false;
  LocationRecord? lastRecord;

  @override
  Future<void> ping({
    required String token,
    required String companyId,
    required String userId,
    required LocationRecord record,
  }) async {
    calls += 1;
    lastRecord = record;
    if (fail) {
      throw const LocationPingException('upload failed');
    }
  }
}

class _FakeStore extends SecureSessionStore {
  _FakeStore({this.token = 'token'});

  final String token;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<String?> readUserId() async => 'user-1';

  @override
  Future<String?> readCompanyId() async => 'company-1';
}

LocationRecord _pending({required int id}) {
  return LocationRecord(
    id: id,
    latitude: 30.04,
    longitude: 31.23,
    accuracy: 8,
    recordedAt: DateTime.utc(2026, 12, 27, 12),
    pendingSync: true,
  );
}

void main() {
  test('marks a row synced only after ping succeeds', () async {
    final repository = _FakeRepository([_pending(id: 7)]);
    final api = _FakePingApi();
    final sync = LocationSyncService(
      repository: repository,
      pingApi: api,
      sessionStore: _FakeStore(),
    );

    await sync.syncPending();

    expect(api.calls, 1);
    expect(api.lastRecord?.id, 7);
    expect(repository.syncedIds, [7]);
    expect(repository.records.single.pendingSync, isFalse);
  });

  test('keeps a row pending when ping fails', () async {
    final repository = _FakeRepository([_pending(id: 3)]);
    final api = _FakePingApi()..fail = true;
    final sync = LocationSyncService(
      repository: repository,
      pingApi: api,
      sessionStore: _FakeStore(),
    );

    await sync.syncPending();

    expect(api.calls, 1);
    expect(repository.syncedIds, isEmpty);
    expect(repository.records.single.pendingSync, isTrue);
  });

  test('does not ping when the session is missing', () async {
    final repository = _FakeRepository([_pending(id: 1)]);
    final api = _FakePingApi();
    final sync = LocationSyncService(
      repository: repository,
      pingApi: api,
      sessionStore: _FakeStore(token: ''),
    );

    await sync.syncPending();

    expect(api.calls, 0);
    expect(repository.records.single.pendingSync, isTrue);
  });

  test('waits before retrying a failed upload', () async {
    var now = DateTime(2026, 12, 28, 12);
    final repository = _FakeRepository([_pending(id: 4)]);
    final api = _FakePingApi()..fail = true;
    final sync = LocationSyncService(
      repository: repository,
      pingApi: api,
      sessionStore: _FakeStore(),
      clock: () => now,
    );

    expect(await sync.syncPending(), isFalse);
    api.fail = false;
    expect(await sync.syncPending(), isFalse);
    expect(api.calls, 1);

    now = now.add(const Duration(minutes: 1));
    expect(await sync.syncPending(), isTrue);
    expect(api.calls, 2);
  });

  test('forced sync retries immediately after a failure', () async {
    final repository = _FakeRepository([_pending(id: 5)]);
    final api = _FakePingApi()..fail = true;
    final sync = LocationSyncService(
      repository: repository,
      pingApi: api,
      sessionStore: _FakeStore(),
    );

    await sync.syncPending();
    api.fail = false;
    expect(await sync.syncPending(force: true), isTrue);
    expect(repository.syncedIds, [5]);
  });

  test('uploads at most 20 pending records in one run', () async {
    final repository = _FakeRepository([
      for (var id = 1; id <= 21; id++) _pending(id: id),
    ]);
    final api = _FakePingApi();
    final sync = LocationSyncService(
      repository: repository,
      pingApi: api,
      sessionStore: _FakeStore(),
    );

    expect(await sync.syncPending(), isTrue);
    expect(api.calls, 20);
    expect(repository.syncedIds, [for (var id = 1; id <= 20; id++) id]);
    expect(repository.records.last.pendingSync, isTrue);
  });

  test(
    'failed markSynced after a successful ping is not an API failure',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('girozi-sync-');
      addTearDown(() async {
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

      TrackingCounters.instance.debugUseLog(
        DiagnosticsLog(
          enabled: true,
          directoryProvider: () async =>
              Directory(p.join(tempDir.path, 'tracking_diagnostics')),
        ),
      );
      await TrackingCounters.instance.initialize();

      final repository = _FakeRepository([_pending(id: 9)])
        ..failMarkSynced = true;
      final api = _FakePingApi();
      final sync = LocationSyncService(
        repository: repository,
        pingApi: api,
        sessionStore: _FakeStore(),
      );

      expect(await sync.syncPending(), isFalse);
      expect(api.calls, 1);
      expect(repository.syncedIds, isEmpty);
      expect(repository.records.single.pendingSync, isTrue);
      expect(TrackingCounters.instance.totals.apiOk, 0);
      expect(TrackingCounters.instance.totals.apiFail, 0);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      final events = await TrackingCounters.instance.recentEvents();
      expect(events.any((line) => line.contains('mark_synced_failed')), isTrue);
      expect(events.any((line) => line.contains('upload_ok')), isFalse);
      expect(events.any((line) => line.contains('ping_failed')), isFalse);
      expect(await sync.syncPending(), isFalse);
      expect(api.calls, 1);
    },
  );

  test('failed ping increments the API failure counter', () async {
    final tempDir = await Directory.systemTemp.createTemp('girozi-sync-fail-');
    addTearDown(() async {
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

    TrackingCounters.instance.debugUseLog(
      DiagnosticsLog(
        enabled: true,
        directoryProvider: () async =>
            Directory(p.join(tempDir.path, 'tracking_diagnostics')),
      ),
    );
    await TrackingCounters.instance.initialize();

    final repository = _FakeRepository([_pending(id: 11)]);
    final api = _FakePingApi()..fail = true;
    final sync = LocationSyncService(
      repository: repository,
      pingApi: api,
      sessionStore: _FakeStore(),
    );

    expect(await sync.syncPending(), isFalse);
    expect(repository.records.single.pendingSync, isTrue);
    expect(TrackingCounters.instance.totals.apiFail, 1);
    expect(TrackingCounters.instance.totals.apiOk, 0);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    final events = await TrackingCounters.instance.recentEvents();
    expect(events.any((line) => line.contains('ping_failed')), isTrue);
    expect(events.any((line) => line.contains('upload_ok')), isFalse);
  });
}
