import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:fleetgo/app.dart';
import 'package:fleetgo/core/database/app_database.dart';
import 'package:fleetgo/features/auth/presentation/auth_controller.dart';
import 'package:fleetgo/features/drivers/data/sqlite_driver_repository.dart';
import 'package:fleetgo/features/drivers/domain/driver.dart';
import 'package:fleetgo/features/vehicles/data/sqlite_vehicle_repository.dart';
import 'package:fleetgo/features/vehicles/domain/vehicle.dart';

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('fleetgo_sprint2_');
    dbPath = p.join(tempDir.path, 'fleetgo_sprint2.db');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('vehicle repository supports CRUD, search, filter, duplicate guard, archive protection, and persistence', () async {
    final firstDb = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: dbPath,
    );
    final repo = SqliteVehicleRepository(appDatabase: firstDb);

    final initial = await repo.fetchVehicles();
    expect(initial.length, 4);

    final created = await repo.createVehicle(
      const VehicleInput(
        plateNumber: ' b  9555  fgo ',
        brand: 'Daihatsu',
        model: 'Gran Max',
        year: 2025,
        type: 'Blind Van',
        capacity: 950,
        capacityUnit: 'kg',
        status: VehicleStatus.available,
        odometerKm: 500,
        notes: 'City delivery unit',
      ),
    );
    expect(created.plateNumber, 'B 9555 FGO');
    expect(created.formattedCapacity, '950 kg');

    await expectLater(
      repo.createVehicle(
        const VehicleInput(
          plateNumber: 'b 9555 fgo',
          brand: 'Daihatsu',
          model: 'Gran Max',
          year: 2025,
          type: 'Blind Van',
          capacity: 950,
          capacityUnit: 'kg',
          status: VehicleStatus.available,
          odometerKm: 500,
        ),
      ),
      throwsA(isA<VehicleException>()),
    );

    final updated = await repo.updateVehicle(
      created.id,
      const VehicleInput(
        plateNumber: 'B 9555 FGO',
        brand: 'Daihatsu',
        model: 'Gran Max Box',
        year: 2025,
        type: 'Box Van',
        capacity: 1.2,
        capacityUnit: 'ton',
        status: VehicleStatus.maintenance,
        odometerKm: 1200,
      ),
    );
    expect(updated.model, 'Gran Max Box');
    expect(updated.status, VehicleStatus.maintenance);

    final searched = await repo.fetchVehicles(search: '9555');
    expect(searched.length, 1);
    expect(searched.first.id, created.id);

    final maintenanceOnly = await repo.fetchVehicles(
      status: VehicleStatus.maintenance,
    );
    expect(maintenanceOnly.any((v) => v.id == created.id), isTrue);

    // Seeded vehicle B 9204 FGO has an active trip, so archiving must fail.
    final activeTripVehicle = initial.firstWhere(
      (v) => v.plateNumber == 'B 9204 FGO',
    );
    await expectLater(
      repo.archiveVehicle(activeTripVehicle.id),
      throwsA(isA<VehicleException>()),
    );

    // Archiving the newly created vehicle succeeds and hides it from active list.
    await repo.archiveVehicle(created.id);
    expect(
      (await repo.fetchVehicles()).any((v) => v.id == created.id),
      isFalse,
    );
    expect(
      (await repo.fetchVehicles(includeArchived: true))
          .any((v) => v.id == created.id && v.isArchived),
      isTrue,
    );

    await repo.restoreVehicle(created.id);
    final restored = await repo.getVehicleById(created.id);
    expect(restored?.isArchived, isFalse);
    expect(restored?.status, VehicleStatus.available);

    await firstDb.close();

    // Reopen DB and verify persistence.
    final reopenedDb = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: dbPath,
    );
    final reopenedRepo = SqliteVehicleRepository(appDatabase: reopenedDb);
    final persisted = await reopenedRepo.getVehicleById(created.id);
    expect(persisted?.plateNumber, 'B 9555 FGO');
    await reopenedDb.close();
  });

  test('driver repository validates SIM, prevents duplicates, protects active trips, and archives cleanly', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final repo = SqliteDriverRepository(appDatabase: appDb);

    final initial = await repo.fetchDrivers();
    expect(initial.length, 2);

    // Reject expired license on active driver.
    await expectLater(
      repo.createDriver(
        const DriverInput(
          fullName: 'Rudi Hartono',
          phone: '081311223344',
          address: 'Jl. Merdeka No. 10, Depok',
          licenseNumber: 'SIM-B1-998877',
          licenseType: 'SIM B1',
          licenseExpiry: '2020-01-01',
          status: DriverStatus.available,
        ),
      ),
      throwsA(isA<DriverException>()),
    );

    final created = await repo.createDriver(
      const DriverInput(
        fullName: 'Rudi Hartono',
        phone: '081311223344',
        address: 'Jl. Merdeka No. 10, Depok',
        licenseNumber: 'sim-b1-998877',
        licenseType: 'SIM B1',
        licenseExpiry: '2029-05-20',
        status: DriverStatus.available,
      ),
    );
    expect(created.licenseNumber, 'SIM-B1-998877');

    // Reject duplicate SIM.
    await expectLater(
      repo.createDriver(
        const DriverInput(
          fullName: 'Other Driver',
          phone: '081355667788',
          address: 'Jl. Sudirman No. 5',
          licenseNumber: 'SIM-B1-998877',
          licenseType: 'SIM B1',
          licenseExpiry: '2029-05-20',
          status: DriverStatus.available,
        ),
      ),
      throwsA(isA<DriverException>()),
    );

    // Seeded driver Budi Santoso has an active trip, so archiving must fail.
    final activeDriver = initial.firstWhere(
      (d) => d.fullName == 'Budi Santoso',
    );
    await expectLater(
      repo.archiveDriver(activeDriver.id),
      throwsA(isA<DriverException>()),
    );

    await repo.archiveDriver(created.id);
    expect((await repo.fetchDrivers()).any((d) => d.id == created.id), isFalse);
    expect(
      (await repo.fetchDrivers(includeArchived: true))
          .any((d) => d.id == created.id && d.isArchived),
      isTrue,
    );

    await appDb.close();
  });

  test(
    'database migrates v1 vehicles and drivers tables to v2 preserving data',
    () async {
      final v1Db = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                full_name TEXT NOT NULL,
                email TEXT NOT NULL UNIQUE,
                password_hash TEXT NOT NULL,
                role TEXT NOT NULL,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                deleted_at TEXT
              )
            ''');
            await db.execute('''
              CREATE TABLE vehicles (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                plate_number TEXT NOT NULL UNIQUE,
                brand TEXT NOT NULL,
                model TEXT NOT NULL,
                year INTEGER NOT NULL,
                type TEXT NOT NULL,
                status TEXT NOT NULL CHECK (status IN ('available', 'in_use', 'maintenance', 'retired')),
                odometer_km INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                deleted_at TEXT
              )
            ''');
            await db.execute('''
              CREATE TABLE drivers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER UNIQUE,
                full_name TEXT NOT NULL,
                phone TEXT NOT NULL,
                license_number TEXT NOT NULL UNIQUE,
                license_expiry TEXT NOT NULL,
                status TEXT NOT NULL CHECK (status IN ('available', 'on_trip', 'off_duty')),
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                deleted_at TEXT
              )
            ''');
            await db.insert('users', {
              'full_name': 'Admin',
              'email': 'admin@fleetgo.local',
              'password_hash': 'hash',
              'role': 'admin',
              'is_active': 1,
              'created_at': '2026-01-01T00:00:00Z',
              'updated_at': '2026-01-01T00:00:00Z',
            });
            await db.insert('vehicles', {
              'plate_number': 'B 1111 OLD',
              'brand': 'Hino',
              'model': 'Ranger',
              'year': 2020,
              'type': 'Truck',
              'status': 'retired',
              'odometer_km': 90000,
              'created_at': '2026-01-01T00:00:00Z',
              'updated_at': '2026-01-01T00:00:00Z',
            });
            await db.insert('drivers', {
              'full_name': 'Old Driver',
              'phone': '0811111111',
              'license_number': 'SIM-OLD-01',
              'license_expiry': '2028-01-01',
              'status': 'available',
              'created_at': '2026-01-01T00:00:00Z',
              'updated_at': '2026-01-01T00:00:00Z',
            });
          },
        ),
      );
      await v1Db.close();

      final upgradedDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final vehicleRepo = SqliteVehicleRepository(appDatabase: upgradedDb);
      final driverRepo = SqliteDriverRepository(appDatabase: upgradedDb);

      final vehicles = await vehicleRepo.fetchVehicles();
      expect(vehicles.length, 1);
      expect(vehicles.first.status, VehicleStatus.inactive);
      expect(vehicles.first.capacityUnit, 'kg');

      final drivers = await driverRepo.fetchDrivers();
      expect(drivers.length, 1);
      expect(drivers.first.licenseType, 'SIM B1');

      await upgradedDb.close();
    },
  );

  testWidgets('Admin can view vehicles and drivers in UI', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final appDb = AppDatabase(
      factory: databaseFactoryFfiNoIsolate,
      customPath: inMemoryDatabasePath,
    );
    await appDb.initialize();
    addTearDown(() async {
      await appDb.close();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(appDb),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const FleetGoApp(),
      ),
    );

    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Admin'));
    await tester.tap(find.text('Admin'));
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    // Navigate to Vehicles via navigation drawer.
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vehicles').last);
    await tester.pumpAndSettle();
    expect(find.text('B 9102 FGO'), findsOneWidget);
    expect(find.byTooltip('Add Vehicle'), findsOneWidget);

    // Navigate to Drivers via navigation drawer.
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drivers').last);
    await tester.pumpAndSettle();
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.byTooltip('Add Driver'), findsOneWidget);
  });
}
