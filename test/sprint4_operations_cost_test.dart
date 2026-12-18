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
import 'package:fleetgo/features/expenses/data/sqlite_expense_repository.dart';
import 'package:fleetgo/features/expenses/domain/expense.dart';
import 'package:fleetgo/features/fuel/data/sqlite_fuel_repository.dart';
import 'package:fleetgo/features/fuel/domain/fuel_transaction.dart';
import 'package:fleetgo/features/maintenance/data/sqlite_maintenance_repository.dart';
import 'package:fleetgo/features/maintenance/domain/maintenance_record.dart';
import 'package:fleetgo/features/trips/data/sqlite_trip_repository.dart';
import 'package:fleetgo/features/trips/domain/trip.dart';
import 'package:fleetgo/features/vehicles/data/sqlite_vehicle_repository.dart';
import 'package:fleetgo/features/vehicles/domain/vehicle.dart';

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('fleetgo_sprint4_');
    dbPath = p.join(tempDir.path, 'fleetgo_sprint4.db');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('maintenance repository syncs vehicle status, blocks active-trip conflicts, and preserves history after vehicle archive', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final maintenanceRepo = SqliteMaintenanceRepository(appDatabase: appDb);
    final vehicleRepo = SqliteVehicleRepository(appDatabase: appDb);
    final driverRepo = SqliteDriverRepository(appDatabase: appDb);
    final tripRepo = SqliteTripRepository(appDatabase: appDb);

    final vehicles = await vehicleRepo.fetchVehicles();
    final freeVehicle = vehicles.firstWhere(
      (v) => v.plateNumber == 'B 9411 FGO',
    );
    final activeTripVehicle = vehicles.firstWhere(
      (v) => v.plateNumber == 'B 9204 FGO',
    );
    final drivers = await driverRepo.fetchDrivers();
    final availableDriver = drivers.firstWhere(
      (d) => d.status.value == 'available',
    );

    // Vehicle currently on an in_progress trip cannot start maintenance.
    await expectLater(
      maintenanceRepo.createRecord(
        MaintenanceInput(
          vehicleId: activeTripVehicle.id,
          serviceType: 'Emergency Repair',
          serviceDate: '2026-12-18',
          odometerKm: 18500,
          cost: 500000,
          status: MaintenanceStatus.inProgress,
        ),
      ),
      throwsA(isA<MaintenanceException>()),
    );

    // Starting maintenance sets vehicle status to maintenance and blocks trip assignment.
    final created = await maintenanceRepo.createRecord(
      MaintenanceInput(
        vehicleId: freeVehicle.id,
        serviceType: 'Oil & Filter Change',
        description: '10,000 km periodic service',
        serviceDate: '2026-12-18',
        odometerKm: 10100,
        workshop: 'Toyota Service Center',
        nextServiceDate: '2027-06-18',
        cost: 850000,
        status: MaintenanceStatus.inProgress,
      ),
    );
    expect(created.cost, 850000.0);
    expect(created.workshop, 'Toyota Service Center');

    final duringMaint = await vehicleRepo.getVehicleById(freeVehicle.id);
    expect(duringMaint?.status, VehicleStatus.maintenance);
    expect(duringMaint?.odometerKm, 10100);

    await expectLater(
      tripRepo.createTrip(
        TripInput(
          vehicleId: freeVehicle.id,
          driverId: availableDriver.id,
          origin: 'Jakarta',
          destination: 'Bogor',
          scheduledAt: '2026-12-19T08:00',
        ),
      ),
      throwsA(isA<TripException>()),
    );

    // Completing maintenance returns vehicle to available.
    final completed = await maintenanceRepo.updateStatus(
      created.id,
      MaintenanceStatus.completed,
    );
    expect(completed.status, MaintenanceStatus.completed);
    expect(
      (await vehicleRepo.getVehicleById(freeVehicle.id))?.status,
      VehicleStatus.available,
    );

    // Archive vehicle and verify maintenance history remains accessible.
    await vehicleRepo.archiveVehicle(freeVehicle.id);
    final history = await maintenanceRepo.fetchRecords(
      vehicleId: freeVehicle.id,
    );
    expect(history.length, 1);
    expect(history.first.vehicleIsArchived, isTrue);
    expect(history.first.serviceType, 'Oil & Filter Change');

    final summary = await maintenanceRepo.fetchSummary(
      vehicleId: freeVehicle.id,
    );
    expect(summary.totalCost, 850000.0);

    await appDb.close();
  });

  test('fuel and expense repositories compute totals accurately, validate references, and retain history on archive', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final fuelRepo = SqliteFuelRepository(appDatabase: appDb);
    final expenseRepo = SqliteExpenseRepository(appDatabase: appDb);
    final vehicleRepo = SqliteVehicleRepository(appDatabase: appDb);

    final vehicles = await vehicleRepo.fetchVehicles();
    final freeVehicle = vehicles.firstWhere(
      (v) => v.plateNumber == 'B 9411 FGO',
    );

    final fuelTx = await fuelRepo.createTransaction(
      FuelTransactionInput(
        vehicleId: freeVehicle.id,
        fuelType: 'Dexlite',
        liters: 32.5,
        pricePerLiter: 14200,
        odometerKm: 9850,
        filledAt: '2026-12-18T10:30',
        notes: 'SPBU KM 19',
      ),
    );
    expect(fuelTx.totalCost, closeTo(461500.0, 0.01));
    expect(
      (await vehicleRepo.getVehicleById(freeVehicle.id))?.odometerKm,
      9850,
    );

    final fuelSummary = await fuelRepo.fetchSummary(vehicleId: freeVehicle.id);
    expect(fuelSummary.transactionCount, 1);
    expect(fuelSummary.totalLiters, closeTo(32.5, 0.01));
    expect(fuelSummary.totalCost, closeTo(461500.0, 0.01));

    await expenseRepo.createExpense(
      ExpenseInput(
        vehicleId: freeVehicle.id,
        category: ExpenseCategory.parking,
        amount: 45000,
        expenseDate: '2026-12-18',
        description: 'Overnight warehouse parking',
        receiptRef: 'PRK-009',
      ),
    );
    await expenseRepo.createExpense(
      ExpenseInput(
        category: ExpenseCategory.tripOperations,
        amount: 120000,
        expenseDate: '2026-12-18',
        description: 'Loading dock permit',
      ),
    );

    final allExpenseSummary = await expenseRepo.fetchSummary();
    // Includes seeded 185000 toll + 45000 parking + 120000 trip operations = 350000.
    expect(allExpenseSummary.expenseCount, 3);
    expect(allExpenseSummary.totalAmount, closeTo(350000.0, 0.01));
    expect(
      allExpenseSummary.totalsByCategory[ExpenseCategory.toll],
      closeTo(185000.0, 0.01),
    );

    // Archive vehicle and verify fuel + expense history remains intact.
    await vehicleRepo.archiveVehicle(freeVehicle.id);
    final vehicleFuel = await fuelRepo.fetchTransactions(
      vehicleId: freeVehicle.id,
    );
    expect(vehicleFuel.length, 1);
    expect(vehicleFuel.first.vehicleIsArchived, isTrue);

    final vehicleExpenses = await expenseRepo.fetchExpenses(
      vehicleId: freeVehicle.id,
    );
    expect(vehicleExpenses.length, 1);
    expect(vehicleExpenses.first.receiptRef, 'PRK-009');

    await appDb.close();
  });

  test('database migrates v3 schema to v4 preserving maintenance, fuel, and expense data', () async {
    final v3Db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 3,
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
                capacity REAL NOT NULL DEFAULT 0,
                capacity_unit TEXT NOT NULL DEFAULT 'kg',
                status TEXT NOT NULL,
                odometer_km INTEGER NOT NULL DEFAULT 0,
                notes TEXT,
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
                address TEXT NOT NULL DEFAULT '',
                license_number TEXT NOT NULL UNIQUE,
                license_type TEXT NOT NULL DEFAULT 'SIM B1',
                license_expiry TEXT NOT NULL,
                status TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                deleted_at TEXT
              )
            ''');
          await db.execute('''
              CREATE TABLE trips (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                trip_code TEXT NOT NULL UNIQUE,
                vehicle_id INTEGER NOT NULL,
                driver_id INTEGER NOT NULL,
                origin TEXT NOT NULL,
                destination TEXT NOT NULL,
                scheduled_at TEXT NOT NULL,
                started_at TEXT,
                completed_at TEXT,
                start_odometer INTEGER,
                end_odometer INTEGER,
                status TEXT NOT NULL,
                notes TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                deleted_at TEXT
              )
            ''');
          await db.execute('''
              CREATE TABLE maintenance_records (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                vehicle_id INTEGER NOT NULL,
                service_type TEXT NOT NULL,
                description TEXT,
                service_date TEXT NOT NULL,
                cost REAL NOT NULL DEFAULT 0,
                status TEXT NOT NULL CHECK (status IN ('scheduled', 'in_progress', 'completed')),
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                deleted_at TEXT
              )
            ''');
          await db.execute('''
              CREATE TABLE fuel_transactions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                vehicle_id INTEGER NOT NULL,
                trip_id INTEGER,
                liters REAL NOT NULL,
                total_cost REAL NOT NULL,
                odometer_km INTEGER NOT NULL,
                filled_at TEXT NOT NULL,
                notes TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                deleted_at TEXT
              )
            ''');
          await db.execute('''
              CREATE TABLE expenses (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                vehicle_id INTEGER,
                trip_id INTEGER,
                category TEXT NOT NULL,
                amount REAL NOT NULL,
                expense_date TEXT NOT NULL,
                description TEXT,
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
          final vId = await db.insert('vehicles', {
            'plate_number': 'B 1234 V3',
            'brand': 'Hino',
            'model': 'Dutro',
            'year': 2022,
            'type': 'Truck',
            'status': 'available',
            'odometer_km': 42000,
            'created_at': '2026-01-01T00:00:00Z',
            'updated_at': '2026-01-01T00:00:00Z',
          });
          await db.insert('maintenance_records', {
            'vehicle_id': vId,
            'service_type': 'Tune Up',
            'service_date': '2026-10-01',
            'cost': 500000,
            'status': 'completed',
            'created_at': '2026-10-01T00:00:00Z',
            'updated_at': '2026-10-01T00:00:00Z',
          });
          await db.insert('fuel_transactions', {
            'vehicle_id': vId,
            'liters': 50.0,
            'total_cost': 700000.0,
            'odometer_km': 42100,
            'filled_at': '2026-10-02T09:00:00Z',
            'created_at': '2026-10-02T09:00:00Z',
            'updated_at': '2026-10-02T09:00:00Z',
          });
          await db.insert('expenses', {
            'vehicle_id': vId,
            'category': 'Toll & Parking',
            'amount': 95000.0,
            'expense_date': '2026-10-02',
            'created_at': '2026-10-02T09:00:00Z',
            'updated_at': '2026-10-02T09:00:00Z',
          });
        },
      ),
    );
    await v3Db.close();

    final upgradedDb = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: dbPath,
    );
    final maintRepo = SqliteMaintenanceRepository(appDatabase: upgradedDb);
    final fuelRepo = SqliteFuelRepository(appDatabase: upgradedDb);
    final expenseRepo = SqliteExpenseRepository(appDatabase: upgradedDb);

    final maintRecords = await maintRepo.fetchRecords();
    expect(maintRecords.length, 1);
    expect(maintRecords.first.odometerKm, 42000);

    final fuelRecords = await fuelRepo.fetchTransactions();
    expect(fuelRecords.length, 1);
    expect(fuelRecords.first.pricePerLiter, closeTo(14000.0, 0.01));
    expect(fuelRecords.first.fuelType, 'Diesel');

    final expenseRecords = await expenseRepo.fetchExpenses();
    expect(expenseRecords.length, 1);
    expect(expenseRecords.first.category, ExpenseCategory.toll);

    await upgradedDb.close();
  });

  testWidgets(
    'Admin can navigate Maintenance, Fuel, and Expenses and Fuel form auto-calculates total cost',
    (tester) async {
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

      // Maintenance screen
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maintenance').last);
      await tester.pumpAndSettle();
      expect(find.text('Brake & Suspension Overhaul'), findsOneWidget);
      expect(find.byTooltip('Add Maintenance'), findsOneWidget);

      // Expenses screen
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Expenses').last);
      await tester.pumpAndSettle();
      expect(find.text('Cipularang toll fee'), findsOneWidget);
      expect(find.byTooltip('Add Expense'), findsOneWidget);

      // Fuel screen & form live total calculation
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fuel').last);
      await tester.pumpAndSettle();
      expect(find.text('Bio Solar'), findsAtLeastNWidgets(1));

      await tester.tap(find.byTooltip('Log Fuel'));
      await tester.pumpAndSettle();
      expect(find.text('Log Fuel Refill'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Liters *'),
        '10',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Price / Liter (Rp) *'),
        '15000',
      );
      await tester.pump();
      expect(find.text('Rp 150.000'), findsOneWidget);
    },
  );
}
