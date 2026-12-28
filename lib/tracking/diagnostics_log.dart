import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'diagnostics_config.dart';

/// Maximum diagnostic event lines kept on disk.
const int diagnosticsMaxLines = 5000;

/// Maximum diagnostic event file size in bytes.
const int diagnosticsMaxBytes = 1024 * 1024;

/// If iOS kills the app, the last persisted snapshot remains.
/// Unsaved data is limited to callback and per-minute counts since the last
/// persist, which happens on the minute timer, app pause, stop, save, or upload.
/// That window is about 60 seconds of callback totals, plus the last unfinished
/// event line if a write did not complete.
const String diagnosticsMaxLossNote =
    'Unexpected termination can lose about 60 seconds of unsaved callback '
    'counts and the last unfinished diagnostic line.';

class DiagnosticTotals {
  DiagnosticTotals({
    this.callbacks = 0,
    this.accepted = 0,
    this.sqliteReads = 0,
    this.sqliteSaveOk = 0,
    this.sqliteSaveFail = 0,
    this.markSyncedOk = 0,
    this.markSyncedFail = 0,
    this.apiAttempts = 0,
    this.apiOk = 0,
    this.apiFail = 0,
    this.streamStarts = 0,
    this.startFailures = 0,
    this.trackingStartedAt,
    this.lastSuccessfulSave,
    this.lastSuccessfulUpload,
    this.lastMinuteSummaryAt,
  });

  int callbacks;
  int accepted;
  int sqliteReads;
  int sqliteSaveOk;
  int sqliteSaveFail;
  int markSyncedOk;
  int markSyncedFail;
  int apiAttempts;
  int apiOk;
  int apiFail;
  int streamStarts;
  int startFailures;
  String? trackingStartedAt;
  String? lastSuccessfulSave;
  String? lastSuccessfulUpload;
  String? lastMinuteSummaryAt;

  DiagnosticTotals copy() {
    return DiagnosticTotals(
      callbacks: callbacks,
      accepted: accepted,
      sqliteReads: sqliteReads,
      sqliteSaveOk: sqliteSaveOk,
      sqliteSaveFail: sqliteSaveFail,
      markSyncedOk: markSyncedOk,
      markSyncedFail: markSyncedFail,
      apiAttempts: apiAttempts,
      apiOk: apiOk,
      apiFail: apiFail,
      streamStarts: streamStarts,
      startFailures: startFailures,
      trackingStartedAt: trackingStartedAt,
      lastSuccessfulSave: lastSuccessfulSave,
      lastSuccessfulUpload: lastSuccessfulUpload,
      lastMinuteSummaryAt: lastMinuteSummaryAt,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'callbacks': callbacks,
      'accepted': accepted,
      'sqliteReads': sqliteReads,
      'sqliteSaveOk': sqliteSaveOk,
      'sqliteSaveFail': sqliteSaveFail,
      'markSyncedOk': markSyncedOk,
      'markSyncedFail': markSyncedFail,
      'apiAttempts': apiAttempts,
      'apiOk': apiOk,
      'apiFail': apiFail,
      'streamStarts': streamStarts,
      'startFailures': startFailures,
      'trackingStartedAt': trackingStartedAt,
      'lastSuccessfulSave': lastSuccessfulSave,
      'lastSuccessfulUpload': lastSuccessfulUpload,
      'lastMinuteSummaryAt': lastMinuteSummaryAt,
    };
  }

  static DiagnosticTotals fromJson(Map<String, dynamic> json) {
    int readInt(String key) => (json[key] as num?)?.toInt() ?? 0;
    String? readString(String key) {
      final value = json[key];
      return value is String && value.isNotEmpty ? value : null;
    }

    return DiagnosticTotals(
      callbacks: readInt('callbacks'),
      accepted: readInt('accepted'),
      sqliteReads: readInt('sqliteReads'),
      sqliteSaveOk: readInt('sqliteSaveOk'),
      sqliteSaveFail: readInt('sqliteSaveFail'),
      markSyncedOk: readInt('markSyncedOk'),
      markSyncedFail: readInt('markSyncedFail'),
      apiAttempts: readInt('apiAttempts'),
      apiOk: readInt('apiOk'),
      apiFail: readInt('apiFail'),
      streamStarts: readInt('streamStarts'),
      startFailures: readInt('startFailures'),
      trackingStartedAt: readString('trackingStartedAt'),
      lastSuccessfulSave: readString('lastSuccessfulSave'),
      lastSuccessfulUpload: readString('lastSuccessfulUpload'),
      lastMinuteSummaryAt: readString('lastMinuteSummaryAt'),
    );
  }

  void reset() {
    callbacks = 0;
    accepted = 0;
    sqliteReads = 0;
    sqliteSaveOk = 0;
    sqliteSaveFail = 0;
    markSyncedOk = 0;
    markSyncedFail = 0;
    apiAttempts = 0;
    apiOk = 0;
    apiFail = 0;
    streamStarts = 0;
    startFailures = 0;
    trackingStartedAt = null;
    lastSuccessfulSave = null;
    lastSuccessfulUpload = null;
    lastMinuteSummaryAt = null;
  }
}

class DiagnosticsLog {
  DiagnosticsLog({
    bool? enabled,
    required Future<Directory> Function() directoryProvider,
    this.maxLines = diagnosticsMaxLines,
    this.maxBytes = diagnosticsMaxBytes,
  }) : _enabledOverride = enabled,
       // Public named argument cannot use a private initializing formal.
       // ignore: prefer_initializing_formals
       _directoryProvider = directoryProvider;

  static final DiagnosticsLog instance = DiagnosticsLog(
    directoryProvider: _defaultDirectory,
  );

  final bool? _enabledOverride;

  bool get enabled => _enabledOverride ?? diagnosticsActive;
  final int maxLines;
  final int maxBytes;
  final Future<Directory> Function() _directoryProvider;

  DiagnosticTotals totals = DiagnosticTotals();
  final List<String> events = [];
  bool _loaded = false;

  static Future<Directory> _defaultDirectory() async {
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'tracking_diagnostics'));
  }

  Future<void> load() async {
    if (!enabled) {
      return;
    }
    try {
      final dir = await _ensureDir();
      totals =
          await _readValidTotals(File(p.join(dir.path, 'totals.json'))) ??
          await _readValidTotals(File(p.join(dir.path, 'totals.json.bak'))) ??
          await _readValidTotals(File(p.join(dir.path, 'totals.json.tmp'))) ??
          DiagnosticTotals();
      final eventsFile = File(p.join(dir.path, 'events.log'));
      events
        ..clear()
        ..addAll(
          await eventsFile.exists()
              ? (await eventsFile.readAsLines()).where(
                  (line) => line.trim().isNotEmpty,
                )
              : const <String>[],
        );
      _loaded = true;
    } catch (_) {
      _loaded = true;
    }
  }

  Future<void> persistTotals() async {
    if (!enabled) {
      return;
    }
    try {
      await _ensureLoaded();
      final dir = await _ensureDir();
      final target = File(p.join(dir.path, 'totals.json'));
      final backup = File(p.join(dir.path, 'totals.json.bak'));
      final temp = File(p.join(dir.path, 'totals.json.tmp'));
      final encoded = jsonEncode(totals.toJson());
      if (_parseTotals(encoded) == null) {
        return;
      }
      await temp.writeAsString(encoded, flush: true);
      if (await _readValidTotals(temp) == null) {
        return;
      }
      // Keep the last valid snapshot in totals.json or totals.json.bak
      // until the new file is committed. Do not delete bak/tmp here.
      if (await _readValidTotals(target) != null) {
        await backup.writeAsString(await target.readAsString(), flush: true);
        if (await _readValidTotals(backup) == null) {
          return;
        }
      }
      await temp.rename(target.path);
    } catch (_) {}
  }

  Future<void> appendEvent(
    String type, [
    Map<String, Object?> fields = const {},
  ]) async {
    if (!enabled) {
      return;
    }
    try {
      await _ensureLoaded();
      final line = _formatEvent(type, fields);
      events.add(line);
      final dir = await _ensureDir();
      final file = File(p.join(dir.path, 'events.log'));
      await file.writeAsString('$line\n', mode: FileMode.append, flush: true);
      await _rotateIfNeeded(file);
    } catch (_) {}
  }

  Future<List<String>> readEvents() async {
    if (!enabled) {
      return const [];
    }
    await _ensureLoaded();
    return List<String>.from(events);
  }

  Future<String> exportReport({
    required String trackingState,
    required int pendingRecords,
    String appVersion = '1.0.0',
  }) async {
    if (!enabled) {
      return '';
    }
    await _ensureLoaded();
    final buffer = StringBuffer()
      ..writeln('Giroz tracking diagnostics')
      ..writeln('generatedAt=${DateTime.now().toUtc().toIso8601String()}')
      ..writeln('platform=ios')
      ..writeln('appVersion=$appVersion')
      ..writeln('diagnosticsEnabled=true')
      ..writeln('trackingState=$trackingState')
      ..writeln('trackingStartedAt=${totals.trackingStartedAt ?? 'none'}')
      ..writeln('lastSuccessfulSave=${totals.lastSuccessfulSave ?? 'none'}')
      ..writeln('lastSuccessfulUpload=${totals.lastSuccessfulUpload ?? 'none'}')
      ..writeln('pendingRecords=$pendingRecords')
      ..writeln('maxLoss=$diagnosticsMaxLossNote')
      ..writeln()
      ..writeln('cumulative:')
      ..writeln('callbacks=${totals.callbacks}')
      ..writeln('accepted=${totals.accepted}')
      ..writeln('sqliteReads=${totals.sqliteReads}')
      ..writeln('sqliteSaveOk=${totals.sqliteSaveOk}')
      ..writeln('sqliteSaveFail=${totals.sqliteSaveFail}')
      ..writeln('markSyncedOk=${totals.markSyncedOk}')
      ..writeln('markSyncedFail=${totals.markSyncedFail}')
      ..writeln('apiAttempts=${totals.apiAttempts}')
      ..writeln('apiOk=${totals.apiOk}')
      ..writeln('apiFail=${totals.apiFail}')
      ..writeln('streamStarts=${totals.streamStarts}')
      ..writeln('startFailures=${totals.startFailures}')
      ..writeln()
      ..writeln('events:');
    for (final line in events) {
      buffer.writeln(line);
    }
    return buffer.toString();
  }

  Future<void> clear() async {
    if (!enabled) {
      return;
    }
    totals.reset();
    events.clear();
    try {
      final dir = await _ensureDir();
      for (final name in [
        'totals.json',
        'totals.json.bak',
        'totals.json.tmp',
        'events.log',
      ]) {
        final file = File(p.join(dir.path, name));
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (_) {}
  }

  Future<DiagnosticTotals?> _readValidTotals(File file) async {
    try {
      if (!await file.exists()) {
        return null;
      }
      return _parseTotals(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  DiagnosticTotals? _parseTotals(String raw) {
    if (raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return DiagnosticTotals.fromJson(decoded);
      }
      if (decoded is Map) {
        return DiagnosticTotals.fromJson(
          decoded.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _ensureLoaded() async {
    if (!_loaded) {
      await load();
    }
  }

  Future<Directory> _ensureDir() async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _rotateIfNeeded(File file) async {
    final fileBytes = await file.exists() ? await file.length() : 0;
    if (events.length <= maxLines && fileBytes <= maxBytes) {
      return;
    }
    final lines = events.toList();
    final lengths = [for (final line in lines) utf8.encode(line).length];
    var encoded = 0;
    if (lines.isNotEmpty) {
      encoded =
          lengths.fold<int>(0, (sum, length) => sum + length) + lines.length;
    }
    var start = 0;
    while (start < lines.length &&
        (lines.length - start > maxLines || encoded > maxBytes)) {
      encoded -= lengths[start] + 1;
      start += 1;
    }
    final kept = lines.sublist(start);
    events
      ..clear()
      ..addAll(kept);
    await file.writeAsString(kept.isEmpty ? '' : '${kept.join('\n')}\n');
  }

  String _formatEvent(String type, Map<String, Object?> fields) {
    final safeType = _safeToken(type) ?? 'event';
    final parts = <String>[DateTime.now().toUtc().toIso8601String(), safeType];
    fields.forEach((key, value) {
      final safeKey = _safeToken(key);
      final safeValue = _safeValue(value);
      if (safeKey == null || safeValue == null) {
        return;
      }
      parts.add('$safeKey=$safeValue');
    });
    return parts.join(' ');
  }

  String? _safeToken(String value) {
    if (value.isEmpty || value.length > 64) {
      return null;
    }
    if (!RegExp(r'^[A-Za-z0-9_./:-]+$').hasMatch(value)) {
      return null;
    }
    return value;
  }

  String? _safeValue(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is num || value is bool) {
      return value.toString();
    }
    return _safeToken(value.toString());
  }
}
