import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import 'database_schema.dart';
import 'database_seeder.dart';

/// Centralized SQLite service managing lifecycle, migrations, and seeding.
class AppDatabase {
  AppDatabase({this.factory, this.customPath});

  final DatabaseFactory? factory;
  final String? customPath;
  Database? _db;
  Future<Database>? _openFuture;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _openFuture ??= _open().whenComplete(() => _openFuture = null);
    _db = await _openFuture!;
    return _db!;
  }

  /// Opens the database and ensures seed data exists when empty.
  Future<void> initialize() async {
    final db = await database;
    await DatabaseSeeder.seedIfEmpty(db);
  }

  Future<Database> _open() async {
    try {
      final resolvedFactory = factory ?? databaseFactory;
      final dbPath =
          customPath ??
          (kIsWeb
              ? AppConstants.databaseName
              : p.join(await getDatabasesPath(), AppConstants.databaseName));

      return await resolvedFactory.openDatabase(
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
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        StateError('Failed to initialize FleetGo SQLite database: $error'),
        stackTrace,
      );
    }
  }

  Future<void> close() async {
    _openFuture = null;
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }
}
