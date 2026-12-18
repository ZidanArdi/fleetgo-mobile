import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/vehicle.dart';
import '../domain/vehicle_repository.dart';

class SqliteVehicleRepository implements VehicleRepository {
  SqliteVehicleRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  static final RegExp _platePattern = RegExp(r'^[A-Z0-9\s-]{3,15}$');

  @override
  Future<List<Vehicle>> fetchVehicles({
    String? search,
    VehicleStatus? status,
    bool includeArchived = false,
  }) async {
    final db = await appDatabase.database;
    final where = <String>[];
    final args = <Object?>[];

    if (!includeArchived) {
      where.add('deleted_at IS NULL');
    }
    if (status != null) {
      where.add('status = ?');
      args.add(status.value);
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      final pattern = '%${query.toLowerCase()}%';
      where.add(
        '(LOWER(plate_number) LIKE ? OR LOWER(brand) LIKE ? OR LOWER(model) LIKE ? OR LOWER(type) LIKE ?)',
      );
      args.addAll([pattern, pattern, pattern, pattern]);
    }

    final rows = await db.query(
      'vehicles',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'deleted_at IS NOT NULL ASC, updated_at DESC, id DESC',
    );
    return rows.map(Vehicle.fromMap).toList();
  }

  @override
  Future<Vehicle?> getVehicleById(int id) async {
    final db = await appDatabase.database;
    final rows = await db.query(
      'vehicles',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Vehicle.fromMap(rows.first);
  }

  @override
  Future<Vehicle> createVehicle(VehicleInput input) async {
    final normalizedPlate = _validateAndNormalize(input);
    final db = await appDatabase.database;

    await _ensureUniquePlate(db, normalizedPlate);

    final now = DateTime.now().toUtc().toIso8601String();
    final id = await db.insert('vehicles', {
      'plate_number': normalizedPlate,
      'brand': input.brand.trim(),
      'model': input.model.trim(),
      'year': input.year,
      'type': input.type.trim(),
      'capacity': input.capacity,
      'capacity_unit': input.capacityUnit.trim(),
      'status': input.status.value,
      'odometer_km': input.odometerKm,
      'tax_expiry_date': _cleanOptional(input.taxExpiryDate),
      'notes': _cleanOptional(input.notes),
      'created_at': now,
      'updated_at': now,
    });

    return (await getVehicleById(id))!;
  }

  @override
  Future<Vehicle> updateVehicle(int id, VehicleInput input) async {
    final normalizedPlate = _validateAndNormalize(input);
    final db = await appDatabase.database;

    final existing = await getVehicleById(id);
    if (existing == null) {
      throw const VehicleException('Vehicle not found.');
    }

    if (input.status != VehicleStatus.inUse) {
      final inProgressTrips = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM trips WHERE vehicle_id = ? AND status = 'in_progress' AND deleted_at IS NULL",
          [id],
        ),
      );
      if ((inProgressTrips ?? 0) > 0) {
        throw const VehicleException(
          'Vehicle is currently on an in-progress trip and must remain In Use.',
        );
      }
    }
    if (input.status != VehicleStatus.maintenance) {
      final inProgressMaintenance = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM maintenance_records WHERE vehicle_id = ? AND status = 'in_progress' AND deleted_at IS NULL",
          [id],
        ),
      );
      if ((inProgressMaintenance ?? 0) > 0) {
        throw const VehicleException(
          'Vehicle has an in-progress maintenance record and must remain in Maintenance.',
        );
      }
    }

    await _ensureUniquePlate(db, normalizedPlate, excludeId: id);

    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'vehicles',
      {
        'plate_number': normalizedPlate,
        'brand': input.brand.trim(),
        'model': input.model.trim(),
        'year': input.year,
        'type': input.type.trim(),
        'capacity': input.capacity,
        'capacity_unit': input.capacityUnit.trim(),
        'status': input.status.value,
        'odometer_km': input.odometerKm,
        'tax_expiry_date': _cleanOptional(input.taxExpiryDate),
        'notes': _cleanOptional(input.notes),
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    return (await getVehicleById(id))!;
  }

  @override
  Future<void> archiveVehicle(int id) async {
    final db = await appDatabase.database;
    final existing = await getVehicleById(id);
    if (existing == null) {
      throw const VehicleException('Vehicle not found.');
    }

    // Preserve relational integrity: block archiving if vehicle has active/scheduled trips or active maintenance.
    final activeTrips = Sqflite.firstIntValue(
      await db.rawQuery(
        "SELECT COUNT(*) FROM trips WHERE vehicle_id = ? AND status IN ('scheduled', 'in_progress') AND deleted_at IS NULL",
        [id],
      ),
    );
    if ((activeTrips ?? 0) > 0) {
      throw const VehicleException(
        'Cannot archive vehicle with scheduled or in-progress trips.',
      );
    }
    final activeMaintenance = Sqflite.firstIntValue(
      await db.rawQuery(
        "SELECT COUNT(*) FROM maintenance_records WHERE vehicle_id = ? AND status = 'in_progress' AND deleted_at IS NULL",
        [id],
      ),
    );
    if ((activeMaintenance ?? 0) > 0) {
      throw const VehicleException(
        'Cannot archive vehicle with in-progress maintenance.',
      );
    }

    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'vehicles',
      {
        'status': VehicleStatus.inactive.value,
        'deleted_at': now,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> restoreVehicle(int id) async {
    final db = await appDatabase.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'vehicles',
      {
        'status': VehicleStatus.available.value,
        'deleted_at': null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  String _validateAndNormalize(VehicleInput input) {
    final plate = input.plateNumber.trim().toUpperCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    if (plate.isEmpty || !_platePattern.hasMatch(plate)) {
      throw const VehicleException(
        'Enter a valid plate number (3-15 alphanumeric characters).',
      );
    }
    if (input.brand.trim().isEmpty || input.model.trim().isEmpty) {
      throw const VehicleException('Brand and model are required.');
    }
    if (input.type.trim().isEmpty) {
      throw const VehicleException('Vehicle type is required.');
    }
    final maxYear = DateTime.now().year + 1;
    if (input.year < 1980 || input.year > maxYear) {
      throw VehicleException('Year must be between 1980 and $maxYear.');
    }
    if (input.capacity <= 0) {
      throw const VehicleException('Capacity must be greater than zero.');
    }
    if (input.capacityUnit.trim().isEmpty) {
      throw const VehicleException('Capacity unit is required.');
    }
    if (input.odometerKm < 0) {
      throw const VehicleException('Odometer cannot be negative.');
    }
    final taxDate = input.taxExpiryDate?.trim() ?? '';
    if (taxDate.isNotEmpty && DateTime.tryParse(taxDate) == null) {
      throw const VehicleException(
        'Enter a valid tax expiry date (YYYY-MM-DD).',
      );
    }
    return plate;
  }

  Future<void> _ensureUniquePlate(
    Database db,
    String normalizedPlate, {
    int? excludeId,
  }) async {
    final where = excludeId == null
        ? 'UPPER(plate_number) = ?'
        : 'UPPER(plate_number) = ? AND id != ?';
    final args = excludeId == null
        ? [normalizedPlate]
        : [normalizedPlate, excludeId];
    final rows = await db.query(
      'vehicles',
      columns: ['id'],
      where: where,
      whereArgs: args,
      limit: 1,
    );
    if (rows.isNotEmpty) {
      throw VehicleException(
        'Plate number "$normalizedPlate" is already registered.',
      );
    }
  }

  String? _cleanOptional(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
