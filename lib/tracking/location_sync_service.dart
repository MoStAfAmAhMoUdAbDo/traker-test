import 'dart:async';

import 'package:dio/dio.dart';

import '../core/network/api_config.dart';
import '../core/storage/secure_session_store.dart';
import 'location_ping_api.dart';
import 'location_repository.dart';
import 'tracking_counters.dart';

class LocationSyncService {
  LocationSyncService({
    LocationRepository? repository,
    LocationPingApi? pingApi,
    SecureSessionStore? sessionStore,
    DateTime Function()? clock,
  }) : _repository = repository ?? LocationRepository(),
       _pingApi = pingApi ?? LocationPingApi(),
       _sessionStore = sessionStore ?? SecureSessionStore(),
       _clock = clock ?? DateTime.now;

  static const _baseRetryDelay = Duration(minutes: 1);
  static const _maxRetryDelay = Duration(minutes: 10);
  static const _maxRecordsPerRun = 20;

  final LocationRepository _repository;
  final LocationPingApi _pingApi;
  final SecureSessionStore _sessionStore;
  final DateTime Function() _clock;
  bool _syncing = false;
  bool _forceRequested = false;
  int _failures = 0;
  DateTime? _retryAfter;

  /// Returns true when at least one row was uploaded.
  /// [force] skips the retry delay after an earlier failure.
  Future<bool> syncPending({bool force = false}) async {
    if (_syncing) {
      _forceRequested = _forceRequested || force;
      return false;
    }
    final retryAfter = _retryAfter;
    if (!force && retryAfter != null && _clock().isBefore(retryAfter)) {
      return false;
    }

    _syncing = true;
    var synced = false;
    var pingAttempted = false;
    var pingSucceeded = false;
    try {
      final pending = await _repository.pendingRecords();
      if (pending.isEmpty) {
        _resetBackoff();
        return false;
      }
      unawaited(
        TrackingCounters.instance.recordEvent('pending_detected', {
          'count': pending.length,
        }),
      );

      final token = await _sessionStore.readToken() ?? '';
      final userId = await _sessionStore.readUserId() ?? '';
      const companyId = ApiConfig.companyId;
      if (token.isEmpty || userId.isEmpty) {
        return false;
      }

      for (final record in pending.take(_maxRecordsPerRun)) {
        final id = record.id;
        if (id == null) {
          continue;
        }
        unawaited(
          TrackingCounters.instance.recordEvent('upload_started', {
            'path': ApiConfig.locationPingPath,
          }),
        );
        pingAttempted = true;
        pingSucceeded = false;
        await _pingApi.ping(
          token: token,
          companyId: companyId,
          userId: userId,
          record: record,
        );
        pingSucceeded = true;
        await _repository.markSynced(id);
        TrackingCounters.instance.addApiSuccess();
        unawaited(TrackingCounters.instance.recordEvent('upload_ok'));
        synced = true;
      }
      _resetBackoff();
    } catch (error) {
      final status = error is DioException ? error.response?.statusCode : null;
      final fields = <String, Object?>{
        'errorType': error.runtimeType.toString(),
      };
      if (status != null) {
        fields['status'] = status;
      }
      if (pingSucceeded) {
        unawaited(
          TrackingCounters.instance.recordEvent('mark_synced_failed', fields),
        );
      } else if (pingAttempted) {
        TrackingCounters.instance.addApiFailure();
        unawaited(TrackingCounters.instance.recordEvent('ping_failed', fields));
      }
      // Keep remaining rows pending and wait before the next attempt.
      _failures += 1;
      final multiplier = 1 << (_failures - 1).clamp(0, 4);
      final delay = _baseRetryDelay * multiplier;
      _retryAfter = _clock().add(
        delay > _maxRetryDelay ? _maxRetryDelay : delay,
      );
      unawaited(
        TrackingCounters.instance.recordEvent('retry_scheduled', {
          'delaySec': _retryAfter!.difference(_clock()).inSeconds,
        }),
      );
    } finally {
      _syncing = false;
    }

    if (_forceRequested) {
      _forceRequested = false;
      if (_retryAfter != null) {
        return await syncPending(force: true) || synced;
      }
    }
    return synced;
  }

  void _resetBackoff() {
    _failures = 0;
    _retryAfter = null;
  }
}
