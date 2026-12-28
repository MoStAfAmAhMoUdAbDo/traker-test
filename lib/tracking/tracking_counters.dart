import 'dart:async';

import 'package:flutter/foundation.dart';

import 'diagnostics_log.dart';

/// iOS diagnostic counters. Collection stays off unless the compile-time flag
/// is set. Callbacks are counted in memory and are not written one by one.
class TrackingCounters {
  TrackingCounters._();

  static final TrackingCounters instance = TrackingCounters._();

  DiagnosticsLog _log = DiagnosticsLog.instance;

  int minuteCallbacks = 0;
  int minuteAccepted = 0;
  int minuteSqliteReads = 0;
  int minuteSqliteSaveOk = 0;
  int minuteSqliteSaveFail = 0;
  int minuteApiAttempts = 0;
  int minuteApiOk = 0;
  int minuteApiFail = 0;

  Timer? _timer;
  bool _initialized = false;
  int _saveSeq = 0;

  bool get _enabled => _log.enabled;

  DiagnosticTotals get totals => _log.totals;

  @visibleForTesting
  void debugUseLog(DiagnosticsLog log) {
    _log = log;
    _initialized = false;
    minuteCallbacks = 0;
    minuteAccepted = 0;
    minuteSqliteReads = 0;
    minuteSqliteSaveOk = 0;
    minuteSqliteSaveFail = 0;
    minuteApiAttempts = 0;
    minuteApiOk = 0;
    minuteApiFail = 0;
  }

  Future<void> initialize() async {
    if (!_enabled || _initialized) {
      return;
    }
    await _log.load();
    _initialized = true;
    await noteMissingIntervalIfNeeded();
  }

  void start() {
    if (!_enabled || _timer != null) {
      return;
    }
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(flush());
    });
  }

  Future<void> stop() async {
    if (!_enabled) {
      return;
    }
    await flush();
    _timer?.cancel();
    _timer = null;
    await recordEvent('timer_cancelled');
  }

  void addStreamStart() {
    if (!_enabled) {
      return;
    }
    _log.totals.streamStarts += 1;
  }

  void addLocationCallback() {
    if (!_enabled) {
      return;
    }
    minuteCallbacks += 1;
    _log.totals.callbacks += 1;
  }

  void addAccepted() {
    if (!_enabled) {
      return;
    }
    minuteAccepted += 1;
    _log.totals.accepted += 1;
  }

  void addSqliteRead() {
    if (!_enabled) {
      return;
    }
    minuteSqliteReads += 1;
    _log.totals.sqliteReads += 1;
  }

  void addSqliteSaveSuccess() {
    if (!_enabled) {
      return;
    }
    minuteSqliteSaveOk += 1;
    _log.totals.sqliteSaveOk += 1;
    _log.totals.lastSuccessfulSave = DateTime.now().toUtc().toIso8601String();
  }

  void addSqliteSaveFailure() {
    if (!_enabled) {
      return;
    }
    minuteSqliteSaveFail += 1;
    _log.totals.sqliteSaveFail += 1;
  }

  void addMarkSyncedSuccess() {
    if (!_enabled) {
      return;
    }
    _log.totals.markSyncedOk += 1;
  }

  void addMarkSyncedFailure() {
    if (!_enabled) {
      return;
    }
    _log.totals.markSyncedFail += 1;
  }

  void addApiRequest() {
    if (!_enabled) {
      return;
    }
    minuteApiAttempts += 1;
    _log.totals.apiAttempts += 1;
  }

  void addApiSuccess() {
    if (!_enabled) {
      return;
    }
    minuteApiOk += 1;
    _log.totals.apiOk += 1;
    _log.totals.lastSuccessfulUpload = DateTime.now().toUtc().toIso8601String();
  }

  void addApiFailure() {
    if (!_enabled) {
      return;
    }
    minuteApiFail += 1;
    _log.totals.apiFail += 1;
  }

  void addStartFailure() {
    if (!_enabled) {
      return;
    }
    _log.totals.startFailures += 1;
  }

  int nextSaveSeq() {
    _saveSeq += 1;
    return _saveSeq;
  }

  Future<void> markTrackingStarted() async {
    if (!_enabled) {
      return;
    }
    _log.totals.trackingStartedAt = DateTime.now().toUtc().toIso8601String();
    await persistNow();
  }

  Future<void> recordEvent(
    String type, [
    Map<String, Object?> fields = const {},
  ]) async {
    if (!_enabled) {
      return;
    }
    await _log.appendEvent(type, fields);
    await persistNow();
  }

  Future<void> persistNow() async {
    if (!_enabled) {
      return;
    }
    await _log.persistTotals();
  }

  Future<void> flush() async {
    if (!_enabled) {
      return;
    }
    await recordEvent('minute', {
      'callbacks': minuteCallbacks,
      'accepted': minuteAccepted,
      'sqliteReads': minuteSqliteReads,
      'sqliteSaveOk': minuteSqliteSaveOk,
      'sqliteSaveFail': minuteSqliteSaveFail,
      'apiAttempts': minuteApiAttempts,
      'apiOk': minuteApiOk,
      'apiFail': minuteApiFail,
    });
    _log.totals.lastMinuteSummaryAt = DateTime.now().toUtc().toIso8601String();
    minuteCallbacks = 0;
    minuteAccepted = 0;
    minuteSqliteReads = 0;
    minuteSqliteSaveOk = 0;
    minuteSqliteSaveFail = 0;
    minuteApiAttempts = 0;
    minuteApiOk = 0;
    minuteApiFail = 0;
    await persistNow();
  }

  Future<void> noteMissingIntervalIfNeeded() async {
    if (!_enabled) {
      return;
    }
    final last = _log.totals.lastMinuteSummaryAt;
    if (last == null) {
      return;
    }
    final parsed = DateTime.tryParse(last);
    if (parsed == null) {
      return;
    }
    final gap = DateTime.now().toUtc().difference(parsed);
    if (gap > const Duration(seconds: 90)) {
      await recordEvent('missing_interval', {'gapSec': gap.inSeconds});
    }
  }

  Future<void> clearReport() async {
    if (!_enabled) {
      return;
    }
    await _log.clear();
    minuteCallbacks = 0;
    minuteAccepted = 0;
    minuteSqliteReads = 0;
    minuteSqliteSaveOk = 0;
    minuteSqliteSaveFail = 0;
    minuteApiAttempts = 0;
    minuteApiOk = 0;
    minuteApiFail = 0;
  }

  Future<String> exportReport({
    required String trackingState,
    required int pendingRecords,
  }) {
    return _log.exportReport(
      trackingState: trackingState,
      pendingRecords: pendingRecords,
    );
  }

  Future<List<String>> recentEvents() => _log.readEvents();
}
