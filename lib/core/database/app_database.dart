import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import 'database_schema.dart';
import 'database_seeder.dart';

/// Manages SQLite lifecycle, migrations, and initial seeding.
class AppDatabase {
  AppDatabase({this.factory, this.customPath});

  final DatabaseFactory? factory;
  final String? customPath;
  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final resolvedFactory = factory ?? databaseFactory;
    final dbPath =
        customPath ??
        p.join(await getDatabasesPath(), AppConstants.databaseName);

    return resolvedFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: AppConstants.databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await DatabaseSchema.createTables(db);
          await DatabaseSeeder.seedIfEmpty(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          // Future schema migrations will be handled here by version step.
        },
      ),
    );
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }
}
