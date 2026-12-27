import 'package:flutter_test/flutter_test.dart';
import 'package:traking_bacground_app_test/core/storage/secure_session_store.dart';
import 'package:traking_bacground_app_test/tracking/location_ping_api.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';
import 'package:traking_bacground_app_test/tracking/location_sync_service.dart';

class _FakeRepository extends LocationRepository {
  _FakeRepository(this.records);

  final List<LocationRecord> records;
  final List<int> syncedIds = [];

  @override
  Future<List<LocationRecord>> pendingRecords() async {
    return records.where((record) => record.pendingSync).toList();
  }

  @override
  Future<void> markSynced(int id) async {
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
}
