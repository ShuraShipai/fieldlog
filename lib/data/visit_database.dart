// lib/data/visit_database.dart
//
// All local storage lives here. Nothing else in the app talks to sqflite,
// so if you ever swap sqflite for Drift or Isar, this is the only file that
// changes. The database file is inside the app's sandbox, which is why the
// visits are still there after a restart (and with no network).

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/visit.dart';

/// What sync needs from storage. Making it an interface is what lets the
/// test exercise the retry logic with no database and no device.
abstract class VisitStore {
  Future<List<Visit>> unsynced();
  Future<void> markSynced(String id, DateTime syncedAt);
  Future<void> markFailed(String id);
}

class VisitDatabase implements VisitStore {
  VisitDatabase._();
  static final VisitDatabase instance = VisitDatabase._();

  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'fieldlog.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE visits (
            id TEXT PRIMARY KEY,
            shop_name TEXT NOT NULL,
            outcome TEXT NOT NULL,
            note TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            sync_state TEXT NOT NULL,
            synced_at INTEGER
          )
        ''');
        // Sync asks for "everything not synced yet" on every retry, so this
        // index keeps that query cheap as the day fills up.
        await db.execute(
          'CREATE INDEX idx_visits_sync_state ON visits (sync_state)',
        );
      },
    );
    return _db!;
  }

  Future<void> insert(Visit visit) async {
    final db = await _database;
    await db.insert(
      'visits',
      visit.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Visits logged today, newest first. "Today" is local midnight to now.
  Future<List<Visit>> visitsToday() async {
    final db = await _database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final rows = await db.query(
      'visits',
      where: 'created_at >= ?',
      whereArgs: [startOfDay.millisecondsSinceEpoch],
      orderBy: 'created_at DESC',
    );
    return rows.map(Visit.fromMap).toList();
  }

  /// Everything the server has not accepted yet, oldest first, so a retry
  /// sends visits in the order the agent logged them.
  Future<List<Visit>> unsynced() async {
    final db = await _database;
    final rows = await db.query(
      'visits',
      where: 'sync_state != ?',
      whereArgs: [SyncState.synced.name],
      orderBy: 'created_at ASC',
    );
    return rows.map(Visit.fromMap).toList();
  }

  Future<void> markSynced(String id, DateTime syncedAt) async {
    final db = await _database;
    await db.update(
      'visits',
      {
        'sync_state': SyncState.synced.name,
        'synced_at': syncedAt.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markFailed(String id) async {
    final db = await _database;
    await db.update(
      'visits',
      {'sync_state': SyncState.failed.name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markPending(String id) async {
    final db = await _database;
    await db.update(
      'visits',
      {'sync_state': SyncState.pending.name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
