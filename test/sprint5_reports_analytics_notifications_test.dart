import 'dart:convert';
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
import 'package:fleetgo/features/dashboard/data/sqlite_dashboard_repository.dart';
import 'package:fleetgo/features/dashboard/domain/dashboard_summary.dart';
import 'package:fleetgo/features/drivers/data/sqlite_driver_repository.dart';
import 'package:fleetgo/features/drivers/domain/driver.dart';
import 'package:fleetgo/features/expenses/data/sqlite_expense_repository.dart';
import 'package:fleetgo/features/expenses/domain/expense.dart';
import 'package:fleetgo/features/fuel/data/sqlite_fuel_repository.dart';
import 'package:fleetgo/features/fuel/domain/fuel_transaction.dart';
import 'package:fleetgo/features/maintenance/data/sqlite_maintenance_repository.dart';
import 'package:fleetgo/features/maintenance/domain/maintenance_record.dart';
import 'package:fleetgo/features/notifications/data/local_notification_service.dart';
import 'package:fleetgo/features/notifications/data/sqlite_reminder_repository.dart';
import 'package:fleetgo/features/notifications/domain/fleet_reminder.dart';
import 'package:fleetgo/features/notifications/presentation/notification_providers.dart';
import 'package:fleetgo/features/reports/data/report_pdf_exporter.dart';
import 'package:fleetgo/features/reports/data/sqlite_report_repository.dart';
import 'package:fleetgo/features/reports/domain/report_models.dart';
import 'package:fleetgo/features/vehicles/data/sqlite_vehicle_repository.dart';

class _FakeLocalNotificationService implements LocalNotificationService {
  bool initialized = false;
  bool permissionRequested = false;
  int syncedCount = 0;
  String? lastImmediateTitle;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<bool> requestPermissions() async {
    permissionRequested = true;
    return true;
  }

  @override
  Future<int> syncReminders(
    List<FleetReminder> reminders, {
    DateTime? now,
  }) async {
    syncedCount = reminders.length;
    return reminders.length;
  }

  @override
  Future<void> showImmediateNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    lastImmediateTitle = title;
  }
}

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('fleetgo_sprint5_');
    dbPath = p.join(tempDir.path, 'fleetgo_sprint5.db');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('dashboard analytics queries SQLite counts, costs, and period filters accurately', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final dashRepo = SqliteDashboardRepository(appDatabase: appDb);
    final expenseRepo = SqliteExpenseRepository(appDatabase: appDb);

    // Add an old expense outside the 7-day window.
    await expenseRepo.createExpense(
      const ExpenseInput(
        category: ExpenseCategory.other,
        amount: 100000,
        expenseDate: '2024-01-15',
        description: 'Historical permit',
      ),
    );

    final allSummary = await dashRepo.fetchSummary(period: DashboardPeriod.all);
    expect(allSummary.totalVehicles, 4);
    expect(allSummary.availableVehicles, 2);
    expect(allSummary.inUseVehicles, 1);
    expect(allSummary.vehiclesInMaintenance, 1);
    expect(allSummary.activeTrips, 1);
    expect(allSummary.scheduledTrips, 1);
    expect(allSummary.maintenanceCount, 1);
    expect(allSummary.totalMaintenanceCost, closeTo(2500000.0, 0.01));
    expect(allSummary.fuelCost, closeTo(630000.0, 0.01));
    // Seeded 185,000 + added 100,000 = 285,000
    expect(allSummary.operationalExpenseCost, closeTo(285000.0, 0.01));
    expect(allSummary.totalCost, closeTo(3415000.0, 0.01));

    final last7Summary = await dashRepo.fetchSummary(
      period: DashboardPeriod.last7Days,
    );
    expect(last7Summary.operationalExpenseCost, closeTo(185000.0, 0.01));

    await appDb.close();
  });

  test('report repository builds all 6 SQLite reports, honors filters, and exports readable PDF bytes', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final reportRepo = SqliteReportRepository(appDatabase: appDb);
    final vehicleRepo = SqliteVehicleRepository(appDatabase: appDb);
    final fuelRepo = SqliteFuelRepository(appDatabase: appDb);
    final maintRepo = SqliteMaintenanceRepository(appDatabase: appDb);

    final vehicles = await vehicleRepo.fetchVehicles();
    final freeVehicle = vehicles.firstWhere(
      (v) => v.plateNumber == 'B 9411 FGO',
    );

    await fuelRepo.createTransaction(
      FuelTransactionInput(
        vehicleId: freeVehicle.id,
        fuelType: 'Pertamax',
        liters: 20,
        pricePerLiter: 13000,
        odometerKm: 9600,
        filledAt: '2026-12-10T09:00',
      ),
    );
    await maintRepo.createRecord(
      MaintenanceInput(
        vehicleId: freeVehicle.id,
        serviceType: 'Wiper Replacement',
        serviceDate: '2026-12-12',
        odometerKm: 9600,
        cost: 150000,
        status: MaintenanceStatus.completed,
      ),
    );

    for (final type in ReportType.values) {
      final report = await reportRepo.generateReport(ReportFilter(type: type));
      expect(report.recordCount, greaterThan(0));
      expect(report.rows.length, report.recordCount);
      expect(report.chartSeries, isNotEmpty);

      final pdfBytes = await ReportPdfExporter.buildPdfBytes(report);
      expect(pdfBytes.length, greaterThan(500));
      expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');
    }

    // Filtered fuel report for freeVehicle only
    final filteredFuel = await reportRepo.generateReport(
      ReportFilter(
        type: ReportType.fuel,
        vehicleId: freeVehicle.id,
        startDate: '2026-12-01',
        endDate: '2026-12-31',
      ),
    );
    expect(filteredFuel.recordCount, 1);
    expect(filteredFuel.numericTotal, closeTo(260000.0, 0.01));

    await appDb.close();
  });

  test('reminder repository generates service, tax, SIM, and trip alerts and respects driver scope', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final reminderRepo = SqliteReminderRepository(appDatabase: appDb);
    final driverRepo = SqliteDriverRepository(appDatabase: appDb);

    await driverRepo.createDriver(
      const DriverInput(
        fullName: 'Expiring SIM Driver',
        phone: '081200011122',
        address: 'Jl. Test',
        licenseNumber: 'SIM-B1-EXP01',
        licenseType: 'SIM B1',
        licenseExpiry: '2026-12-25',
        status: DriverStatus.available,
      ),
    );

    final refNow = DateTime(2026, 12, 18, 9, 0);
    final adminReminders = await reminderRepo.fetchUpcomingReminders(
      now: refNow,
      windowDays: 30,
      includeFleetAdminReminders: true,
    );

    // Seeded v3 tax due 2026-12-28, seeded maintenance in_progress, expiring SIM 2026-12-25, seeded scheduled trip TRP-2026-002.
    expect(
      adminReminders.any((r) => r.type == ReminderType.maintenanceDue),
      isTrue,
    );
    expect(
      adminReminders.any((r) => r.type == ReminderType.vehicleTaxDue),
      isTrue,
    );
    expect(
      adminReminders.any((r) => r.type == ReminderType.driverLicenseDue),
      isTrue,
    );
    expect(
      adminReminders.any((r) => r.type == ReminderType.scheduledTrip),
      isTrue,
    );

    // Driver user id 3 (Budi Santoso) should not get admin maintenance/tax alerts.
    final driverReminders = await reminderRepo.fetchUpcomingReminders(
      now: refNow,
      windowDays: 30,
      restrictToDriverUserId: 3,
      includeFleetAdminReminders: false,
    );
    expect(
      driverReminders.any((r) => r.type == ReminderType.maintenanceDue),
      isFalse,
    );
    expect(
      driverReminders.any((r) => r.type == ReminderType.vehicleTaxDue),
      isFalse,
    );

    await appDb.close();
  });

  test('database migrates v4 vehicles table to v5 preserving data and adding tax_expiry_date', () async {
    final v4Db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 4,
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
            'plate_number': 'B 4444 V4',
            'brand': 'Isuzu',
            'model': 'Traga',
            'year': 2023,
            'type': 'Pickup',
            'status': 'available',
            'odometer_km': 15000,
            'created_at': '2026-01-01T00:00:00Z',
            'updated_at': '2026-01-01T00:00:00Z',
          });
        },
      ),
    );
    await v4Db.close();

    final upgradedDb = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: dbPath,
    );
    final vehicleRepo = SqliteVehicleRepository(appDatabase: upgradedDb);
    final vehicles = await vehicleRepo.fetchVehicles();
    expect(vehicles.length, 1);
    expect(vehicles.first.plateNumber, 'B 4444 V4');
    expect(vehicles.first.taxExpiryDate, isNull);

    await upgradedDb.close();
  });

  testWidgets(
    'Admin can open Reports with charts and sync Local Reminders in UI',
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

      final fakeNotif = _FakeLocalNotificationService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(appDb),
            sharedPreferencesProvider.overrideWithValue(prefs),
            localNotificationServiceProvider.overrideWithValue(fakeNotif),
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

      // Open Reminders screen from Dashboard app bar bell icon.
      await tester.tap(find.byTooltip('Reminders & Alerts'));
      await tester.pumpAndSettle();
      expect(find.text('On-Device Local Notifications'), findsOneWidget);

      await tester.tap(find.textContaining('Grant & Sync'));
      await tester.pumpAndSettle();
      expect(fakeNotif.permissionRequested, isTrue);
      expect(fakeNotif.syncedCount, greaterThan(0));

      await tester.tap(find.text('Test Alert'));
      await tester.pumpAndSettle();
      expect(fakeNotif.lastImmediateTitle, 'FleetGo Local Reminder');

      // Back to Dashboard, then open Reports via drawer.
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reports').last);
      await tester.tap(find.text('Reports').last);
      await tester.pumpAndSettle();

      final reportListScrollable = find
          .descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byType(Scrollable),
          )
          .first;
      expect(find.text('Trips Report'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('TRP-2026-001'),
        200,
        scrollable: reportListScrollable,
      );
      expect(find.text('TRP-2026-001'), findsOneWidget);

      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Expenses'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Expenses'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Expenses Report'),
        -200,
        scrollable: reportListScrollable,
      );
      expect(find.text('Expenses Report'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Cipularang toll fee'),
        200,
        scrollable: reportListScrollable,
      );
      expect(find.text('Cipularang toll fee'), findsOneWidget);
    },
  );
}
