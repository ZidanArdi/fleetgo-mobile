import 'package:sqflite/sqflite.dart';

import '../utils/password_hasher.dart';

class DatabaseSeeder {
  const DatabaseSeeder._();

  static Future<void> seedIfEmpty(Database db) async {
    final existing = await db.rawQuery('SELECT COUNT(*) AS cnt FROM users');
    final count = Sqflite.firstIntValue(existing) ?? 0;
    if (count > 0) return;

    await db.transaction(_insertSeedData);
  }

  /// Clears all local tables and restores the synthetic demo dataset.
  static Future<void> resetDemoData(Database db) async {
    await db.transaction((txn) async {
      await txn.delete('expenses');
      await txn.delete('fuel_transactions');
      await txn.delete('maintenance_records');
      await txn.delete('trips');
      await txn.delete('drivers');
      await txn.delete('vehicles');
      await txn.delete('users');

      final seqTables = await txn.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sqlite_sequence'",
      );
      if (seqTables.isNotEmpty) {
        await txn.delete('sqlite_sequence');
      }

      await _insertSeedData(txn);
    });
  }

  static Future<void> _insertSeedData(Transaction txn) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await txn.insert('users', {
      'full_name': 'Fleet Administrator',
      'email': 'admin@fleetgo.local',
      'password_hash': PasswordHasher.hashPassword('Admin123!'),
      'role': 'admin',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });

    await txn.insert('users', {
      'full_name': 'Operations Manager',
      'email': 'manager@fleetgo.local',
      'password_hash': PasswordHasher.hashPassword('Manager123!'),
      'role': 'manager',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });

    final driverUserId = await txn.insert('users', {
      'full_name': 'Budi Santoso',
      'email': 'driver@fleetgo.local',
      'password_hash': PasswordHasher.hashPassword('Driver123!'),
      'role': 'driver',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });

    final v1 = await txn.insert('vehicles', {
      'plate_number': 'B 9102 FGO',
      'brand': 'Mitsubishi',
      'model': 'Fuso Canter',
      'year': 2023,
      'type': 'Box Truck',
      'capacity': 5000.0,
      'capacity_unit': 'kg',
      'status': 'available',
      'odometer_km': 34200,
      'tax_expiry_date': '2027-01-15',
      'created_at': now,
      'updated_at': now,
    });

    final v2 = await txn.insert('vehicles', {
      'plate_number': 'B 9204 FGO',
      'brand': 'Isuzu',
      'model': 'Elf NMR',
      'year': 2024,
      'type': 'Cargo Van',
      'capacity': 3500.0,
      'capacity_unit': 'kg',
      'status': 'in_use',
      'odometer_km': 18450,
      'tax_expiry_date': '2027-05-20',
      'created_at': now,
      'updated_at': now,
    });

    final v3 = await txn.insert('vehicles', {
      'plate_number': 'B 9308 FGO',
      'brand': 'Hino',
      'model': 'Dutro 130',
      'year': 2022,
      'type': 'Flatbed',
      'capacity': 7.5,
      'capacity_unit': 'ton',
      'status': 'maintenance',
      'odometer_km': 61800,
      'tax_expiry_date': '2026-12-28',
      'created_at': now,
      'updated_at': now,
    });

    await txn.insert('vehicles', {
      'plate_number': 'B 9411 FGO',
      'brand': 'Toyota',
      'model': 'HiAce Commuter',
      'year': 2024,
      'type': 'Utility Van',
      'capacity': 1200.0,
      'capacity_unit': 'kg',
      'status': 'available',
      'odometer_km': 9500,
      'created_at': now,
      'updated_at': now,
    });

    final d1 = await txn.insert('drivers', {
      'user_id': driverUserId,
      'full_name': 'Budi Santoso',
      'phone': '081234567890',
      'address': 'Jl. Logistik Raya No. 12, Jakarta Timur',
      'license_number': 'SIM-B1-001928',
      'license_type': 'SIM B1',
      'license_expiry': '2028-06-30',
      'status': 'on_trip',
      'created_at': now,
      'updated_at': now,
    });

    final d2 = await txn.insert('drivers', {
      'user_id': null,
      'full_name': 'Agus Wijaya',
      'phone': '081298765432',
      'address': 'Jl. Industri Barat No. 45, Bekasi',
      'license_number': 'SIM-B2-004512',
      'license_type': 'SIM B2',
      'license_expiry': '2027-11-15',
      'status': 'available',
      'created_at': now,
      'updated_at': now,
    });

    final activeTripId = await txn.insert('trips', {
      'trip_code': 'TRP-2026-001',
      'vehicle_id': v2,
      'driver_id': d1,
      'origin': 'Jakarta Hub',
      'destination': 'Bandung Warehouse',
      'scheduled_at': now,
      'started_at': now,
      'start_odometer': 18400,
      'status': 'in_progress',
      'notes': 'Priority logistics dispatch',
      'created_at': now,
      'updated_at': now,
    });

    await txn.insert('trips', {
      'trip_code': 'TRP-2026-002',
      'vehicle_id': v1,
      'driver_id': d2,
      'origin': 'Jakarta Hub',
      'destination': 'Semarang Depot',
      'scheduled_at': now,
      'start_odometer': 34200,
      'status': 'scheduled',
      'notes': 'Regular freight schedule',
      'created_at': now,
      'updated_at': now,
    });

    await txn.insert('maintenance_records', {
      'vehicle_id': v3,
      'service_type': 'Brake & Suspension Overhaul',
      'description': 'Scheduled 60,000 km inspection',
      'service_date': now,
      'odometer_km': 61800,
      'workshop': 'Bengkel Hino Resmi Jakarta',
      'next_service_date': '2027-03-15',
      'cost': 2500000.0,
      'status': 'in_progress',
      'created_at': now,
      'updated_at': now,
    });

    await txn.insert('fuel_transactions', {
      'vehicle_id': v2,
      'trip_id': activeTripId,
      'fuel_type': 'Bio Solar',
      'liters': 45.0,
      'price_per_liter': 14000.0,
      'total_cost': 630000.0,
      'odometer_km': 18400,
      'filled_at': now,
      'notes': 'Initial trip refuel',
      'created_at': now,
      'updated_at': now,
    });

    await txn.insert('expenses', {
      'vehicle_id': v2,
      'trip_id': activeTripId,
      'category': 'toll',
      'amount': 185000.0,
      'expense_date': now,
      'description': 'Cipularang toll fee',
      'receipt_ref': 'RCP-TOL-001',
      'created_at': now,
      'updated_at': now,
    });
  }
}
