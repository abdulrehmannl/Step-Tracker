import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/session.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('step_tracker.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
CREATE TABLE sessions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  activityType TEXT NOT NULL,
  startTime TEXT NOT NULL,
  endTime TEXT,
  totalActiveDurationSeconds INTEGER NOT NULL,
  totalSteps INTEGER NOT NULL,
  totalDistanceMeters REAL NOT NULL,
  sessionDate TEXT NOT NULL
  )
''');
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    // v1 → v2: add sessionDate column
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE sessions ADD COLUMN sessionDate TEXT NOT NULL DEFAULT ''",
      );
      final rows = await db.query('sessions', columns: ['id', 'startTime']);
      for (final row in rows) {
        final start = DateTime.parse(row['startTime'] as String);
        await db.update(
          'sessions',
          {'sessionDate': Session.dateOnly(start)},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }

    // v2 → v3: fix startTime values that were stored in UTC instead of local.
    // Previously, FlutterForegroundTask.onStart(timestamp) gave UTC time.
    // We now use DateTime.now() (local) — this migration corrects old rows.
    if (oldVersion < 3) {
      final offsetSeconds = DateTime.now().timeZoneOffset.inSeconds;
      if (offsetSeconds != 0) {
        final rows =
            await db.query('sessions', columns: ['id', 'startTime']);
        for (final row in rows) {
          // The stored value has UTC hour values but no 'Z' suffix,
          // so we simply add the local offset to get the true local time.
          final stored = DateTime.parse(row['startTime'] as String);
          final corrected = stored.add(Duration(seconds: offsetSeconds));
          await db.update(
            'sessions',
            {
              'startTime': corrected.toIso8601String(),
              'sessionDate': Session.dateOnly(corrected),
            },
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
    }
  }

  Future<Session> create(Session session) async {
    final db = await instance.database;
    final id = await db.insert('sessions', session.toMap());
    return Session(
      id: id,
      activityType: session.activityType,
      startTime: session.startTime,
      endTime: session.endTime,
      totalActiveDurationSeconds: session.totalActiveDurationSeconds,
      totalSteps: session.totalSteps,
      totalDistanceMeters: session.totalDistanceMeters,
      sessionDate: session.sessionDate,
    );
  }

  Future<List<Session>> readAllSessions() async {
    final db = await instance.database;
    final result = await db.query(
      'sessions',
      orderBy: 'sessionDate DESC, startTime DESC',
    );
    return result.map((json) => Session.fromMap(json)).toList();
  }

  Future<int> delete(int id) async {
    final db = await instance.database;
    return await db.delete(
      'sessions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future close() async {
    final db = _database;
    if (db != null) {
      _database = null; // Null first so getter re-initializes if called again
      await db.close();
    }
  }
}
