import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class SettingsDatabase {
  static final SettingsDatabase instance = SettingsDatabase._init();
  static Database? _database;

  SettingsDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('settings_database.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE Settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<Map<String, String>> getAll() async {
    final db = await instance.database;
    final rows = await db.query('Settings');
    return {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
  }

  Future<void> set(String key, String value) async {
    final db = await instance.database;
    await db.insert(
      'Settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> remove(String key) async {
    final db = await instance.database;
    await db.delete('Settings', where: 'key = ?', whereArgs: [key]);
  }

  Future<void> clearAll() async {
    final db = await instance.database;
    await db.delete('Settings');
  }
}
// demo@foodbuddy.app / foodbuddy