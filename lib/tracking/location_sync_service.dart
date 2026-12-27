import '../core/network/api_config.dart';
import '../core/storage/secure_session_store.dart';
import 'location_ping_api.dart';
import 'location_repository.dart';

class LocationSyncService {
  LocationSyncService({
    LocationRepository? repository,
    LocationPingApi? pingApi,
    SecureSessionStore? sessionStore,
  }) : _repository = repository ?? LocationRepository(),
       _pingApi = pingApi ?? LocationPingApi(),
       _sessionStore = sessionStore ?? SecureSessionStore();

  final LocationRepository _repository;
  final LocationPingApi _pingApi;
  final SecureSessionStore _sessionStore;
  bool _syncing = false;

  Future<void> syncPending() async {
    if (_syncing) {
      return;
    }
    _syncing = true;
    try {
      final token = await _sessionStore.readToken() ?? '';
      final userId = await _sessionStore.readUserId() ?? '';
      const companyId = ApiConfig.companyId;
      if (token.isEmpty || userId.isEmpty) {
        return;
      }

      final pending = await _repository.pendingRecords();
      for (final record in pending) {
        final id = record.id;
        if (id == null) {
          continue;
        }
        await _pingApi.ping(
          token: token,
          companyId: companyId,
          userId: userId,
          record: record,
        );
        await _repository.markSynced(id);
      }
    } catch (_) {
      // Keep remaining rows pending so the next save or reconnect can retry.
    } finally {
      _syncing = false;
    }
  }
}
