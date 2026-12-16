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
    tempDir = await Directory.systemTemp.createTemp('fleetgo_sprint3_');
    dbPath = p.join(tempDir.path, 'fleetgo_sprint3.db');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('trip repository enforces assignment rules, odometer validation, atomic status sync, and cancel history', () async {
    final appDb = AppDatabase(factory: databaseFactoryFfi, customPath: dbPath);
    final tripRepo = SqliteTripRepository(appDatabase: appDb);
    final vehicleRepo = SqliteVehicleRepository(appDatabase: appDb);
    final driverRepo = SqliteDriverRepository(appDatabase: appDb);

    final vehicles = await vehicleRepo.fetchVehicles();
    final drivers = await driverRepo.fetchDrivers();

    // Seeded v3 (B 9308 FGO) is in maintenance -> must be rejected.
    final maintenanceVehicle = vehicles.firstWhere(
      (v) => v.status == VehicleStatus.maintenance,
    );
    final freeVehicle = vehicles.firstWhere(
      (v) => v.plateNumber == 'B 9411 FGO',
    );
    final busyVehicle = vehicles.firstWhere(
      (v) => v.plateNumber == 'B 9204 FGO',
    );

    final newDriver = await driverRepo.createDriver(
      const DriverInput(
        fullName: 'Dedi Kurniawan',
        phone: '081277788899',
        address: 'Jl. Gatot Subroto No. 88',
        licenseNumber: 'SIM-B1-778899',
        licenseType: 'SIM B1',
        licenseExpiry: '2029-12-31',
        status: DriverStatus.available,
      ),
    );

    await expectLater(
      tripRepo.createTrip(
        TripInput(
          vehicleId: maintenanceVehicle.id,
          driverId: newDriver.id,
          origin: 'Jakarta',
          destination: 'Surabaya',
          scheduledAt: '2026-12-20T08:00',
        ),
      ),
      throwsA(isA<TripException>()),
    );

    // Busy vehicle (active trip TRP-2026-001) -> must be rejected.
    await expectLater(
      tripRepo.createTrip(
        TripInput(
          vehicleId: busyVehicle.id,
          driverId: newDriver.id,
          origin: 'Jakarta',
          destination: 'Surabaya',
          scheduledAt: '2026-12-20T08:00',
        ),
      ),
      throwsA(isA<TripException>()),
    );

    // Busy driver (Budi Santoso on TRP-2026-001) -> must be rejected.
    final busyDriver = drivers.firstWhere((d) => d.fullName == 'Budi Santoso');
    await expectLater(
      tripRepo.createTrip(
        TripInput(
          vehicleId: freeVehicle.id,
          driverId: busyDriver.id,
          origin: 'Jakarta',
          destination: 'Surabaya',
          scheduledAt: '2026-12-20T08:00',
        ),
      ),
      throwsA(isA<TripException>()),
    );

    // Valid trip creation -> start -> complete.
    final created = await tripRepo.createTrip(
      TripInput(
        vehicleId: freeVehicle.id,
        driverId: newDriver.id,
        origin: 'Jakarta Hub',
        destination: 'Cirebon Depot',
        scheduledAt: '2026-12-20T09:00',
        startOdometer: 9500,
        notes: 'Express cargo',
      ),
    );
    expect(created.status, TripStatus.scheduled);
    expect(created.tripCode, startsWith('TRP-'));

    final started = await tripRepo.startTrip(created.id, startOdometer: 9520);
    expect(started.status, TripStatus.inProgress);
    expect(started.startOdometer, 9520);
    expect(
      (await vehicleRepo.getVehicleById(freeVehicle.id))?.status,
      VehicleStatus.inUse,
    );
    expect(
      (await driverRepo.getDriverById(newDriver.id))?.status,
      DriverStatus.onTrip,
    );

    // End odometer < start odometer -> must be rejected.
    await expectLater(
      tripRepo.completeTrip(created.id, endOdometer: 9500),
      throwsA(isA<TripException>()),
    );

    final completed = await tripRepo.completeTrip(
      created.id,
      endOdometer: 9850,
    );
    expect(completed.status, TripStatus.completed);
    expect(completed.distanceKm, 330);

    final updatedVehicle = await vehicleRepo.getVehicleById(freeVehicle.id);
    expect(updatedVehicle?.status, VehicleStatus.available);
    expect(updatedVehicle?.odometerKm, 9850);
    expect(
      (await driverRepo.getDriverById(newDriver.id))?.status,
      DriverStatus.available,
    );

    // Create another trip, start it, then cancel -> history preserved & resources freed.
    final secondTrip = await tripRepo.createTrip(
      TripInput(
        vehicleId: freeVehicle.id,
        driverId: newDriver.id,
        origin: 'Cirebon Depot',
        destination: 'Jakarta Hub',
        scheduledAt: '2026-12-21T10:00',
      ),
    );
    await tripRepo.startTrip(secondTrip.id);
    final cancelled = await tripRepo.cancelTrip(secondTrip.id);
    expect(cancelled.status, TripStatus.cancelled);
    expect(
      (await vehicleRepo.getVehicleById(freeVehicle.id))?.status,
      VehicleStatus.available,
    );
    expect(
      (await driverRepo.getDriverById(newDriver.id))?.status,
      DriverStatus.available,
    );

    await appDb.close();
  });

  testWidgets('Driver only sees assigned trips and cannot schedule new trips', (
    tester,
  ) async {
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
    await tester.ensureVisible(find.text('Driver'));
    await tester.tap(find.text('Driver'));
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trips').last);
    await tester.pumpAndSettle();

    // Driver Budi Santoso is assigned to TRP-2026-001, not TRP-2026-002.
    expect(find.text('TRP-2026-001'), findsOneWidget);
    expect(find.text('TRP-2026-002'), findsNothing);
    expect(find.byTooltip('Schedule Trip'), findsNothing);
  });
}
