import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_recorder.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';

class _FakeRepository extends LocationRepository {
  DateTime? lastAcceptedAt;
  int saveCount = 0;
  bool failNextSave = false;

  @override
  Future<DateTime?> lastRecordedAt() async => lastAcceptedAt;

  @override
  Future<void> saveAccepted({
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime recordedAt,
  }) async {
    if (failNextSave) {
      failNextSave = false;
      throw Exception('save failed');
    }
    saveCount += 1;
    lastAcceptedAt = recordedAt;
  }

  @override
  Future<LocationRecord?> latest() async => null;
}

Position _position() {
  return Position(
    longitude: 31.2,
    latitude: 30.0,
    timestamp: DateTime(2026, 12, 27, 12),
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
  test('failed save can be retried by the next fix', () async {
    final repository = _FakeRepository()..failNextSave = true;
    final recorder = LocationRecorder(repository: repository);

    expect(await recorder.recordIfAccepted(_position()), isFalse);
    expect(repository.saveCount, 0);
    expect(repository.lastAcceptedAt, isNull);

    expect(await recorder.recordIfAccepted(_position()), isTrue);
    expect(repository.saveCount, 1);
  });
}
