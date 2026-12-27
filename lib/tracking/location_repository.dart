import 'location_database.dart';
import 'location_record.dart';

class LocationRepository {
  LocationRepository({LocationDatabase? database})
    : _database = database ?? LocationDatabase.instance;

  final LocationDatabase _database;

  Future<void> saveAccepted({
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime recordedAt,
  }) {
    return _database.insert(
      LocationRecord(
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
        recordedAt: recordedAt,
        pendingSync: true,
      ),
    );
  }

  Future<DateTime?> lastRecordedAt() async {
    final latest = await _database.latest();
    return latest?.recordedAt;
  }

  Future<LocationRecord?> latest() => _database.latest();

  Future<int> pendingCount() => _database.pendingCount();

  Future<int> totalCount() => _database.totalCount();

  Future<List<LocationRecord>> allRecords() => _database.allRecords();

  Future<List<LocationRecord>> pendingRecords() => _database.pendingRecords();

  Future<void> markSynced(int id) => _database.markSynced(id);
}
