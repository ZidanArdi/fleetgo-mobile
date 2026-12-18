import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:fleetgo/core/constants/app_constants.dart';
import 'package:fleetgo/core/database/app_database.dart';
import 'package:fleetgo/features/auth/data/sqlite_auth_repository.dart';
import 'package:fleetgo/features/auth/domain/app_user.dart';
import 'package:fleetgo/features/dashboard/data/sqlite_dashboard_repository.dart';

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('fleetgo_test_');
    dbPath = p.join(tempDir.path, 'fleetgo_test.db');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'database initializes schema, seeds accounts, and hashes passwords',
    () async {
      final appDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final db = await appDb.database;

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
      );
      final tableNames = tables.map((r) => r['name']! as String).toSet();

      expect(
        tableNames,
        containsAll([
          'users',
          'vehicles',
          'drivers',
          'trips',
          'maintenance_records',
          'fuel_transactions',
          'expenses',
        ]),
      );

      final users = await db.query('users');
      expect(users.length, 3);
      for (final row in users) {
        final hash = row['password_hash']! as String;
        expect(hash.contains(':'), isTrue);
        expect(hash, isNot(contains('Admin123!')));
        expect(hash, isNot(contains('Manager123!')));
        expect(hash, isNot(contains('Driver123!')));
      }

      await appDb.close();
    },
  );

  test(
    'login succeeds with seed account, fails on wrong password, and logs out',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final appDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final authRepo = SqliteAuthRepository(
        appDatabase: appDb,
        preferences: prefs,
      );

      await expectLater(
        authRepo.login(email: 'admin@fleetgo.local', password: 'WrongPassword'),
        throwsA(isA<AuthException>()),
      );
      expect(await authRepo.restoreSession(), isNull);

      final admin = await authRepo.login(
        email: 'admin@fleetgo.local',
        password: 'Admin123!',
      );
      expect(admin.role, UserRole.admin);
      expect(await authRepo.restoreSession(), isNotNull);

      await authRepo.logout();
      expect(await authRepo.restoreSession(), isNull);

      await appDb.close();
    },
  );

  test('role access control enforces module permissions per role', () async {
    final prefs = await SharedPreferences.getInstance();
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final authRepo = SqliteAuthRepository(
      appDatabase: appDb,
      preferences: prefs,
    );

    final admin = await authRepo.login(
      email: 'admin@fleetgo.local',
      password: 'Admin123!',
    );
    expect(admin.canAccessModule(AppModule.vehicles), isTrue);
    expect(admin.canAccessModule(AppModule.maintenance), isTrue);
    expect(admin.canAccessModule(AppModule.expenses), isTrue);

    final manager = await authRepo.login(
      email: 'manager@fleetgo.local',
      password: 'Manager123!',
    );
    expect(manager.canAccessModule(AppModule.vehicles), isTrue);
    expect(manager.canAccessModule(AppModule.trips), isTrue);
    expect(manager.canAccessModule(AppModule.reports), isTrue);
    expect(manager.canAccessModule(AppModule.maintenance), isFalse);
    expect(manager.canAccessModule(AppModule.fuel), isFalse);

    final driver = await authRepo.login(
      email: 'driver@fleetgo.local',
      password: 'Driver123!',
    );
    expect(driver.canAccessModule(AppModule.trips), isTrue);
    expect(driver.canAccessModule(AppModule.profile), isTrue);
    expect(driver.canAccessModule(AppModule.vehicles), isFalse);
    expect(driver.canAccessModule(AppModule.reports), isFalse);

    await appDb.close();
  });

  test(
    'dashboard fetches real SQLite counts and persists data across reopen',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final firstDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final firstAuth = SqliteAuthRepository(
        appDatabase: firstDb,
        preferences: prefs,
      );
      final firstDash = SqliteDashboardRepository(appDatabase: firstDb);

      await firstAuth.login(
        email: 'manager@fleetgo.local',
        password: 'Manager123!',
      );
      final initialSummary = await firstDash.fetchSummary();
      expect(initialSummary.totalVehicles, 4);
      expect(initialSummary.availableVehicles, 2);
      expect(initialSummary.vehiclesInMaintenance, 1);
      expect(initialSummary.activeTrips, 1);
      expect(initialSummary.totalDrivers, 2);

      final now = DateTime.now().toUtc().toIso8601String();
      final rawDb = await firstDb.database;
      await rawDb.insert('vehicles', {
        'plate_number': 'B 9999 NEW',
        'brand': 'Suzuki',
        'model': 'Carry',
        'year': 2025,
        'type': 'Pickup',
        'status': 'available',
        'odometer_km': 100,
        'created_at': now,
        'updated_at': now,
      });
      await firstDb.close();

      // Reopen with a brand new AppDatabase instance pointing to the same SQLite file.
      final reopenedDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final reopenedAuth = SqliteAuthRepository(
        appDatabase: reopenedDb,
        preferences: prefs,
      );
      final reopenedDash = SqliteDashboardRepository(appDatabase: reopenedDb);

      final restoredUser = await reopenedAuth.restoreSession();
      expect(restoredUser, isNotNull);
      expect(restoredUser!.email, 'manager@fleetgo.local');

      final persistedSummary = await reopenedDash.fetchSummary();
      expect(persistedSummary.totalVehicles, 5);
      expect(persistedSummary.availableVehicles, 3);

      await reopenedDb.close();
    },
  );
}
