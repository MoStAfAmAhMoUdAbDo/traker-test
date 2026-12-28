import 'package:flutter_test/flutter_test.dart';
import 'package:traking_bacground_app_test/tracking/location_throttle.dart';

void main() {
  const throttle = LocationThrottle();
  final start = DateTime(2026, 12, 27, 12);

  test('accepts the first location', () {
    expect(throttle.shouldAccept(now: start, lastAcceptedAt: null), isTrue);
  });

  test('rejects a location at 54 seconds', () {
    expect(
      throttle.shouldAccept(
        now: start.add(const Duration(seconds: 54)),
        lastAcceptedAt: start,
      ),
      isFalse,
    );
  });

  test('accepts a location at 55 seconds even if the user is stationary', () {
    expect(
      throttle.shouldAccept(
        now: start.add(const Duration(seconds: 55)),
        lastAcceptedAt: start,
      ),
      isTrue,
    );
  });

  test('subsequent updates keep the same 55-second minimum interval', () {
    final secondAcceptedAt = start.add(const Duration(seconds: 55));

    expect(
      throttle.shouldAccept(
        now: secondAcceptedAt.add(const Duration(seconds: 54)),
        lastAcceptedAt: secondAcceptedAt,
      ),
      isFalse,
    );
    expect(
      throttle.shouldAccept(
        now: secondAcceptedAt.add(const Duration(seconds: 55)),
        lastAcceptedAt: secondAcceptedAt,
      ),
      isTrue,
    );
  });

  test('rejects a location when the clock moves backward', () {
    expect(
      throttle.shouldAccept(
        now: start.subtract(const Duration(seconds: 1)),
        lastAcceptedAt: start,
      ),
      isFalse,
    );
  });
}
