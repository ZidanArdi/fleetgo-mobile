import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:fleetgo/app.dart';
import 'package:fleetgo/core/constants/app_constants.dart';
import 'package:fleetgo/core/database/app_database.dart';
import 'package:fleetgo/core/router/app_router.dart';
import 'package:fleetgo/core/utils/password_hasher.dart';
import 'package:fleetgo/features/auth/data/sqlite_auth_repository.dart';
import 'package:fleetgo/features/auth/domain/app_user.dart';
import 'package:fleetgo/features/auth/presentation/auth_controller.dart';
import 'package:fleetgo/features/dashboard/data/sqlite_dashboard_repository.dart';
import 'package:fleetgo/features/drivers/data/sqlite_driver_repository.dart';
import 'package:fleetgo/features/drivers/domain/driver.dart';
import 'package:fleetgo/features/expenses/data/sqlite_expense_repository.dart';
import 'package:fleetgo/features/expenses/domain/expense.dart';
import 'package:fleetgo/features/fuel/data/sqlite_fuel_repository.dart';
import 'package:fleetgo/features/fuel/domain/fuel_transaction.dart';
import 'package:fleetgo/features/maintenance/data/sqlite_maintenance_repository.dart';
import 'package:fleetgo/features/maintenance/domain/maintenance_record.dart';
import 'package:fleetgo/features/notifications/data/sqlite_reminder_repository.dart';
import 'package:fleetgo/features/reports/data/report_pdf_exporter.dart';
import 'package:fleetgo/features/reports/data/sqlite_report_repository.dart';
import 'package:fleetgo/features/reports/domain/report_models.dart';
import 'package:fleetgo/features/trips/data/sqlite_trip_repository.dart';
import 'package:fleetgo/features/vehicles/data/sqlite_vehicle_repository.dart';
import 'package:fleetgo/features/vehicles/domain/vehicle.dart';

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('fleetgo_sprint6_');
    dbPath = p.join(tempDir.path, 'fleetgo_sprint6.db');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('security review: password hashing, inactive user rejection, and driver trip isolation', () async {
    final prefs = await SharedPreferences.getInstance();
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final authRepo = SqliteAuthRepository(
      appDatabase: appDb,
      preferences: prefs,
    );
    final tripRepo = SqliteTripRepository(appDatabase: appDb);

    // Salted hashes produce unique digests for identical passwords.
    final hash1 = PasswordHasher.hashPassword('Secret123!');
    final hash2 = PasswordHasher.hashPassword('Secret123!');
    expect(hash1, isNot(equals(hash2)));
    expect(PasswordHasher.verifyPassword('Secret123!', hash1), isTrue);
    expect(PasswordHasher.verifyPassword('Wrong123!', hash1), isFalse);
    expect(PasswordHasher.verifyPassword('Secret123!', 'malformed'), isFalse);

    // Driver cannot read a trip not assigned to them via getTripById.
    final driver = await authRepo.login(
      email: 'driver@fleetgo.local',
      password: 'Driver123!',
    );
    final allTrips = await tripRepo.fetchTrips();
    final otherTrip = allTrips.firstWhere((t) => t.driverUserId != driver.id);
    expect(
      await tripRepo.getTripById(otherTrip.id, restrictToUserId: driver.id),
      isNull,
    );
    final ownTrip = allTrips.firstWhere((t) => t.driverUserId == driver.id);
    expect(
      await tripRepo.getTripById(ownTrip.id, restrictToUserId: driver.id),
      isNotNull,
    );

    // Deactivating the user invalidates session restoration and blocks login.
    final db = await appDb.database;
    await db.update(
      'users',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [driver.id],
    );
    expect(await authRepo.restoreSession(), isNull);
    await expectLater(
      authRepo.login(email: 'driver@fleetgo.local', password: 'Driver123!'),
      throwsA(isA<AuthException>()),
    );

    await appDb.close();
  });

  test('integration review: empty database handles dashboard, reports, PDF, and reminders cleanly', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final db = await appDb.database;

    // Clear all operational data while preserving users table.
    await db.delete('expenses');
    await db.delete('fuel_transactions');
    await db.delete('maintenance_records');
    await db.delete('trips');
    await db.delete('drivers');
    await db.delete('vehicles');

    final dashRepo = SqliteDashboardRepository(appDatabase: appDb);
    final summary = await dashRepo.fetchSummary();
    expect(summary.totalVehicles, 0);
    expect(summary.activeTrips, 0);
    expect(summary.totalDrivers, 0);
    expect(summary.totalCost, 0);

    final reportRepo = SqliteReportRepository(appDatabase: appDb);
    for (final type in ReportType.values) {
      final report = await reportRepo.generateReport(ReportFilter(type: type));
      expect(report.recordCount, 0);
      expect(report.rows, isEmpty);
      final pdfBytes = await ReportPdfExporter.buildPdfBytes(report);
      expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');
    }

    final reminderRepo = SqliteReminderRepository(appDatabase: appDb);
    expect(await reminderRepo.fetchUpcomingReminders(), isEmpty);

    await appDb.close();
  });

  test('integration review: active trip/maintenance blocks manual status override and invalid inputs are rejected', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final vehicleRepo = SqliteVehicleRepository(appDatabase: appDb);
    final driverRepo = SqliteDriverRepository(appDatabase: appDb);
    final maintRepo = SqliteMaintenanceRepository(appDatabase: appDb);
    final fuelRepo = SqliteFuelRepository(appDatabase: appDb);
    final expenseRepo = SqliteExpenseRepository(appDatabase: appDb);

    final vehicles = await vehicleRepo.fetchVehicles();
    final inUseVehicle = vehicles.firstWhere(
      (v) => v.status == VehicleStatus.inUse,
    );
    final maintVehicle = vehicles.firstWhere(
      (v) => v.status == VehicleStatus.maintenance,
    );
    final drivers = await driverRepo.fetchDrivers();
    final onTripDriver = drivers.firstWhere(
      (d) => d.status == DriverStatus.onTrip,
    );

    // Cannot force an in-use vehicle back to available while trip is in_progress.
    await expectLater(
      vehicleRepo.updateVehicle(
        inUseVehicle.id,
        VehicleInput(
          plateNumber: inUseVehicle.plateNumber,
          brand: inUseVehicle.brand,
          model: inUseVehicle.model,
          year: inUseVehicle.year,
          type: inUseVehicle.type,
          capacity: inUseVehicle.capacity,
          capacityUnit: inUseVehicle.capacityUnit,
          status: VehicleStatus.available,
          odometerKm: inUseVehicle.odometerKm,
        ),
      ),
      throwsA(isA<VehicleException>()),
    );

    // Cannot archive or override status of a vehicle with in-progress maintenance.
    await expectLater(
      vehicleRepo.archiveVehicle(maintVehicle.id),
      throwsA(isA<VehicleException>()),
    );
    await expectLater(
      vehicleRepo.updateVehicle(
        maintVehicle.id,
        VehicleInput(
          plateNumber: maintVehicle.plateNumber,
          brand: maintVehicle.brand,
          model: maintVehicle.model,
          year: maintVehicle.year,
          type: maintVehicle.type,
          capacity: maintVehicle.capacity,
          capacityUnit: maintVehicle.capacityUnit,
          status: VehicleStatus.available,
          odometerKm: maintVehicle.odometerKm,
        ),
      ),
      throwsA(isA<VehicleException>()),
    );

    // Cannot override an on-trip driver to inactive while trip is in_progress.
    await expectLater(
      driverRepo.updateDriver(
        onTripDriver.id,
        DriverInput(
          fullName: onTripDriver.fullName,
          phone: onTripDriver.phone,
          address: onTripDriver.address,
          licenseNumber: onTripDriver.licenseNumber,
          licenseType: onTripDriver.licenseType,
          licenseExpiry: onTripDriver.licenseExpiry,
          status: DriverStatus.inactive,
        ),
      ),
      throwsA(isA<DriverException>()),
    );

    // Invalid negative cost / liters / amount rejected.
    await expectLater(
      maintRepo.createRecord(
        MaintenanceInput(
          vehicleId: inUseVehicle.id,
          serviceType: 'Check',
          serviceDate: '2026-12-18',
          odometerKm: 1000,
          cost: -1,
          status: MaintenanceStatus.scheduled,
        ),
      ),
      throwsA(isA<MaintenanceException>()),
    );
    await expectLater(
      fuelRepo.createTransaction(
        FuelTransactionInput(
          vehicleId: inUseVehicle.id,
          fuelType: 'Diesel',
          liters: 0,
          pricePerLiter: 10000,
          odometerKm: 1000,
          filledAt: '2026-12-18T10:00',
        ),
      ),
      throwsA(isA<FuelException>()),
    );
    await expectLater(
      expenseRepo.createExpense(
        const ExpenseInput(
          category: ExpenseCategory.other,
          amount: -5000,
          expenseDate: '2026-12-18',
        ),
      ),
      throwsA(isA<ExpenseException>()),
    );

    await appDb.close();
  });

  test('resetDemoData restores synthetic dataset cleanly and persists across reopen', () async {
    final firstDb = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: dbPath,
    );
    final vehicleRepo = SqliteVehicleRepository(appDatabase: firstDb);
    await vehicleRepo.createVehicle(
      const VehicleInput(
        plateNumber: 'B 9999 TST',
        brand: 'Mitsubishi',
        model: 'Canter',
        year: 2025,
        type: 'Box Truck',
        capacity: 4000,
        capacityUnit: 'kg',
        status: VehicleStatus.available,
        odometerKm: 100,
      ),
    );
    expect((await vehicleRepo.fetchVehicles()).length, 5);

    await firstDb.resetDemoData();
    expect((await vehicleRepo.fetchVehicles()).length, 4);
    await firstDb.close();

    final reopenedDb = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: dbPath,
    );
    final reopenedVehicles = SqliteVehicleRepository(appDatabase: reopenedDb);
    expect((await reopenedVehicles.fetchVehicles()).length, 4);
    await reopenedDb.close();
  });

  testWidgets(
    'integration test: route guards block unauthorized modules and session persists across app restart',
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

      Future<void> mountApp() async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(appDb),
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: const FleetGoApp(),
          ),
        );
        await tester.pumpAndSettle();
      }

      ProviderContainer currentContainer() =>
          ProviderScope.containerOf(tester.element(find.byType(FleetGoApp)));

      await mountApp();

      // 1. Login as Manager via LoginScreen.
      await tester.ensureVisible(find.text('Manager'));
      await tester.tap(find.text('Manager'));
      await tester.pump();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
      await tester.tap(find.widgetWithText(FilledButton, 'Login'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome, Operations Manager'), findsOneWidget);

      // Manager is redirected away from Admin-only routes (/vehicles/new, /maintenance).
      currentContainer().read(appRouterProvider).go('/vehicles/new');
      await tester.pumpAndSettle();
      expect(find.text('Add Vehicle'), findsNothing);

      currentContainer().read(appRouterProvider).go('/maintenance');
      await tester.pumpAndSettle();
      expect(find.text('Fleet Overview'), findsOneWidget);

      // Manager does not see Reset Demo Data on Profile.
      currentContainer().read(appRouterProvider).go(AppModule.profile.path);
      await tester.pumpAndSettle();
      expect(find.text('Reset Demo Data'), findsNothing);

      // 2. Simulate closing and reopening the app: session stays logged in as Manager.
      await mountApp();
      expect(find.text('Welcome, Operations Manager'), findsOneWidget);

      // 3. Logout via navigation drawer and login as Driver, verify route guard & trip isolation.
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Logout').last);
      await tester.tap(find.text('Logout').last);
      await tester.pumpAndSettle();
      expect(find.text('Sign in to FleetGo'), findsOneWidget);

      await tester.ensureVisible(find.text('Driver'));
      await tester.tap(find.text('Driver'));
      await tester.pump();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
      await tester.tap(find.widgetWithText(FilledButton, 'Login'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome, Budi Santoso'), findsOneWidget);
      currentContainer().read(appRouterProvider).go('/trips/2');
      await tester.pumpAndSettle();
      expect(find.text('Trip not found'), findsOneWidget);

      // 4. Logout, login as Admin, and verify Reset Demo Data in Profile.
      await currentContainer().read(authControllerProvider.notifier).logout();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Admin'));
      await tester.tap(find.text('Admin'));
      await tester.pump();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
      await tester.tap(find.widgetWithText(FilledButton, 'Login'));
      await tester.pumpAndSettle();

      currentContainer().read(appRouterProvider).go(AppModule.profile.path);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Reset Demo Data'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Reset Demo Data'), findsOneWidget);
    },
  );
}
