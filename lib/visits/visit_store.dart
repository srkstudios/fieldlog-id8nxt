import 'package:sqflite/sqflite.dart';

import 'visit.dart';

class VisitStore {
  VisitStore(this.factory, {this.path = 'fieldlog.db'});

  final DatabaseFactory factory;
  final String path;
  Future<Database>? _opening;

  Future<Database> get _db => _opening ??= _open();

  Future<Database> _open() async {
    try {
      return await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
            CREATE TABLE visits (
              id TEXT PRIMARY KEY NOT NULL,
              shop TEXT NOT NULL,
              outcome TEXT NOT NULL,
              note TEXT NOT NULL,
              created INTEGER NOT NULL,
              synced INTEGER
            )
          ''');
            await db.execute('CREATE INDEX visit_date ON visits(created)');
            await db.execute('CREATE INDEX visit_sync ON visits(synced)');
          },
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<void> close() async {
    final db = await _opening;
    _opening = null;
    await db?.close();
  }

  Future<void> insert(Visit visit) async {
    await (await _db).insert('visits', visit.toRow());
  }

  Future<VisitLog> read(DateTime now) async {
    // Calendar boundaries handle local days that last 23 or 25 hours.
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    return (await _db).transaction((tx) async {
      final rows = await tx.query(
        'visits',
        where: 'created >= ? AND created < ?',
        whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
        orderBy: 'created DESC, rowid DESC',
      );
      final totals = (await tx.rawQuery('''
        SELECT (SELECT count(*) FROM visits WHERE synced IS NULL) AS pending,
               max(synced) AS latest FROM visits
      ''')).single;
      return (
        today: rows.map(Visit.fromRow).toList(),
        pending: totals['pending'] as int,
        lastSync: Visit.readTime(totals['latest']),
      );
    });
  }

  Future<List<Visit>> pending() async {
    final rows = await (await _db).query(
      'visits',
      where: 'synced IS NULL',
      orderBy: 'created, rowid',
    );
    return rows.map(Visit.fromRow).toList();
  }

  Future<void> acknowledge(String id) async {
    await (await _db).update(
      'visits',
      {'synced': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ? AND synced IS NULL',
      whereArgs: [id],
    );
  }
}
