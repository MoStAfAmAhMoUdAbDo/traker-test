import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'location_record.dart';
import 'tracking_counters.dart';

class LocationDatabase {
  LocationDatabase._();

  static final LocationDatabase instance = LocationDatabase._();

  static const _dbName = 'location_tracking.db';
  static const table = 'location_records';

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) {
      return existing;
    }
    final dbPath = p.join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            accuracy REAL NOT NULL,
            recorded_at_ms INTEGER NOT NULL,
            pending_sync INTEGER NOT NULL DEFAULT 1
          )
        ''');
      },
    );
    return _db!;
  }

  Future<int> insert(LocationRecord record) async {
    final db = await database;
    try {
      final id = await db.insert(table, record.toMap()..remove('id'));
      TrackingCounters.instance.addSqliteSaveSuccess();
      return id;
    } catch (_) {
      TrackingCounters.instance.addSqliteSaveFailure();
      rethrow;
    }
  }

  Future<LocationRecord?> latest() async {
    TrackingCounters.instance.addSqliteRead();
    final db = await database;
    final rows = await db.query(
      table,
      orderBy: 'recorded_at_ms DESC',
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return LocationRecord.fromMap(rows.first);
  }

  Future<int> pendingCount() async {
    TrackingCounters.instance.addSqliteRead();
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM $table WHERE pending_sync = 1',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<int> totalCount() async {
    TrackingCounters.instance.addSqliteRead();
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) AS count FROM $table');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<LocationRecord>> allRecords() async {
    TrackingCounters.instance.addSqliteRead();
    final db = await database;
    final rows = await db.query(table, orderBy: 'recorded_at_ms DESC');
    return rows.map(LocationRecord.fromMap).toList();
  }

  Future<List<LocationRecord>> pendingRecords() async {
    TrackingCounters.instance.addSqliteRead();
    final db = await database;
    final rows = await db.query(
      table,
      where: 'pending_sync = 1',
      orderBy: 'recorded_at_ms ASC',
    );
    return rows.map(LocationRecord.fromMap).toList();
  }

  Future<void> markSynced(int id) async {
    final db = await database;
    try {
      await db.update(
        table,
        {'pending_sync': 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      TrackingCounters.instance.addMarkSyncedSuccess();
    } catch (_) {
      TrackingCounters.instance.addMarkSyncedFailure();
      rethrow;
    }
  }
}
