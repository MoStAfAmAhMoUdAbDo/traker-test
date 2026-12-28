import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:traking_bacground_app_test/tracking/location_record.dart';
import 'package:traking_bacground_app_test/tracking/location_recorder.dart';
import 'package:traking_bacground_app_test/tracking/location_repository.dart';

class _FakeRepository extends LocationRepository {
  DateTime? lastAcceptedAt;
  int saveCount = 0;
  bool failNextSave = false;
  int readCount = 0;

  @override
  Future<DateTime?> lastRecordedAt() async {
    readCount += 1;
    return lastAcceptedAt;
  }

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

class _DelayedRepository extends _FakeRepository {
  Completer<void>? gate;

  @override
  Future<DateTime?> lastRecordedAt() async {
    final pending = gate;
    if (pending != null) {
      await pending.future;
    }
    return super.lastRecordedAt();
  }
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

  test('overlapping fixes save only once', () async {
    final repository = _FakeRepository();
    final recorder = LocationRecorder(repository: repository);

    final results = await Future.wait([
      recorder.recordIfAccepted(_position()),
      recorder.recordIfAccepted(_position()),
    ]);

    expect(results, [true, false]);
    expect(repository.saveCount, 1);
  });

  test('early fixes skip the database read', () async {
    final repository = _FakeRepository();
    final recorder = LocationRecorder(repository: repository);

    expect(await recorder.recordIfAccepted(_position()), isTrue);
    expect(await recorder.recordIfAccepted(_position()), isFalse);
    expect(repository.readCount, 1);
  });

  test('pause during an in-progress save does not write a record', () async {
    final repository = _DelayedRepository()..gate = Completer<void>();
    final recorder = LocationRecorder(repository: repository);

    final pending = recorder.recordIfAccepted(_position());
    recorder.pause();
    repository.gate!.complete();

    expect(await pending, isFalse);
    expect(repository.saveCount, 0);
  });

  test('a paused recorder rejects later fixes', () async {
    final repository = _FakeRepository();
    final recorder = LocationRecorder(repository: repository);

    recorder.pause();
    expect(await recorder.recordIfAccepted(_position()), isFalse);
    expect(repository.saveCount, 0);

    recorder.resume();
    expect(await recorder.recordIfAccepted(_position()), isTrue);
    expect(repository.saveCount, 1);
  });
}
