import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../drivers/domain/driver.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/trip.dart';
import '../domain/trip_repository.dart';

class SqliteTripRepository implements TripRepository {
  SqliteTripRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  static const String _selectWithJoins = '''
    SELECT
      t.*,
      v.plate_number AS vehicle_plate,
      v.brand AS vehicle_brand,
      v.model AS vehicle_model,
      d.full_name AS driver_name,
      d.user_id AS driver_user_id
    FROM trips t
    INNER JOIN vehicles v ON v.id = t.vehicle_id
    INNER JOIN drivers d ON d.id = t.driver_id
  ''';

  @override
  Future<List<Trip>> fetchTrips({
    String? search,
    TripStatus? status,
    int? vehicleId,
    int? driverId,
    String? datePrefix,
    int? restrictToUserId,
  }) async {
    final db = await appDatabase.database;
    final where = <String>['t.deleted_at IS NULL'];
    final args = <Object?>[];

    if (restrictToUserId != null) {
      where.add('d.user_id = ?');
      args.add(restrictToUserId);
    }
    if (status != null) {
      where.add('t.status = ?');
      args.add(status.value);
    }
    if (vehicleId != null) {
      where.add('t.vehicle_id = ?');
      args.add(vehicleId);
    }
    if (driverId != null) {
      where.add('t.driver_id = ?');
      args.add(driverId);
    }
    final date = datePrefix?.trim() ?? '';
    if (date.isNotEmpty) {
      where.add('t.scheduled_at LIKE ?');
      args.add('$date%');
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      final pattern = '%${query.toLowerCase()}%';
      where.add(
        '(LOWER(t.trip_code) LIKE ? OR LOWER(t.origin) LIKE ? OR LOWER(t.destination) LIKE ? OR LOWER(v.plate_number) LIKE ? OR LOWER(d.full_name) LIKE ?)',
      );
      args.addAll([pattern, pattern, pattern, pattern, pattern]);
    }

    final rows = await db.rawQuery('''
      $_selectWithJoins
      WHERE ${where.join(' AND ')}
      ORDER BY
        CASE t.status
          WHEN 'in_progress' THEN 0
          WHEN 'scheduled' THEN 1
          WHEN 'completed' THEN 2
          ELSE 3
        END ASC,
        t.scheduled_at DESC,
        t.id DESC
    ''', args);

    return rows.map(Trip.fromMap).toList();
  }

  @override
  Future<Trip?> getTripById(int id, {int? restrictToUserId}) async {
    final db = await appDatabase.database;
    final where = <String>['t.id = ?', 't.deleted_at IS NULL'];
    final args = <Object?>[id];
    if (restrictToUserId != null) {
      where.add('d.user_id = ?');
      args.add(restrictToUserId);
    }
    final rows = await db.rawQuery('''
      $_selectWithJoins
      WHERE ${where.join(' AND ')}
      LIMIT 1
      ''', args);
    if (rows.isEmpty) return null;
    return Trip.fromMap(rows.first);
  }

  @override
  Future<List<Vehicle>> fetchAssignableVehicles({int? currentTripId}) async {
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT *
      FROM vehicles
      WHERE deleted_at IS NULL
        AND status NOT IN ('maintenance', 'inactive')
        AND id NOT IN (
          SELECT vehicle_id
          FROM trips
          WHERE deleted_at IS NULL
            AND status IN ('scheduled', 'in_progress')
            AND id != ?
        )
      ORDER BY plate_number ASC
      ''',
      [currentTripId ?? -1],
    );
    return rows.map(Vehicle.fromMap).toList();
  }

  @override
  Future<List<Driver>> fetchAssignableDrivers({int? currentTripId}) async {
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT d.*, u.email AS linked_user_email
      FROM drivers d
      LEFT JOIN users u ON u.id = d.user_id
      WHERE d.deleted_at IS NULL
        AND d.status NOT IN ('inactive', 'off_duty')
        AND d.id NOT IN (
          SELECT driver_id
          FROM trips
          WHERE deleted_at IS NULL
            AND status IN ('scheduled', 'in_progress')
            AND id != ?
        )
      ORDER BY d.full_name ASC
      ''',
      [currentTripId ?? -1],
    );
    return rows.map(Driver.fromMap).toList();
  }

  @override
  Future<Trip> createTrip(TripInput input) async {
    _validateInput(input);
    final db = await appDatabase.database;

    final id = await db.transaction((txn) async {
      final vehicleOdometer = await _validateAssignment(
        txn,
        vehicleId: input.vehicleId,
        driverId: input.driverId,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      final tripCode = await _generateTripCode(txn);
      return txn.insert('trips', {
        'trip_code': tripCode,
        'vehicle_id': input.vehicleId,
        'driver_id': input.driverId,
        'origin': input.origin.trim(),
        'destination': input.destination.trim(),
        'scheduled_at': input.scheduledAt.trim(),
        'start_odometer': input.startOdometer ?? vehicleOdometer,
        'status': TripStatus.scheduled.value,
        'notes': _cleanOptional(input.notes),
        'created_at': now,
        'updated_at': now,
      });
    });

    return (await getTripById(id))!;
  }

  @override
  Future<Trip> updateTrip(int id, TripInput input) async {
    _validateInput(input);
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await _getRawTrip(txn, id);
      if (existing == null) {
        throw const TripException('Trip not found.');
      }
      if (TripStatus.fromValue(existing['status']! as String) !=
          TripStatus.scheduled) {
        throw const TripException('Only scheduled trips can be edited.');
      }

      final vehicleOdometer = await _validateAssignment(
        txn,
        vehicleId: input.vehicleId,
        driverId: input.driverId,
        excludeTripId: id,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'trips',
        {
          'vehicle_id': input.vehicleId,
          'driver_id': input.driverId,
          'origin': input.origin.trim(),
          'destination': input.destination.trim(),
          'scheduled_at': input.scheduledAt.trim(),
          'start_odometer': input.startOdometer ?? vehicleOdometer,
          'notes': _cleanOptional(input.notes),
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });

    return (await getTripById(id))!;
  }

  @override
  Future<Trip> startTrip(int id, {int? startOdometer}) async {
    if (startOdometer != null && startOdometer < 0) {
      throw const TripException('Start odometer cannot be negative.');
    }
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await _getRawTrip(txn, id);
      if (existing == null) {
        throw const TripException('Trip not found.');
      }
      final status = TripStatus.fromValue(existing['status']! as String);
      if (status != TripStatus.scheduled) {
        throw const TripException('Only scheduled trips can be started.');
      }

      final vehicleId = existing['vehicle_id']! as int;
      final driverId = existing['driver_id']! as int;
      final vehicleOdometer = await _validateAssignment(
        txn,
        vehicleId: vehicleId,
        driverId: driverId,
        excludeTripId: id,
      );

      final effectiveStartOdo =
          startOdometer ??
          (existing['start_odometer'] as num?)?.toInt() ??
          vehicleOdometer;
      final now = DateTime.now().toUtc().toIso8601String();

      await txn.update(
        'trips',
        {
          'status': TripStatus.inProgress.value,
          'started_at': now,
          'start_odometer': effectiveStartOdo,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.update(
        'vehicles',
        {'status': VehicleStatus.inUse.value, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [vehicleId],
      );
      await txn.update(
        'drivers',
        {'status': DriverStatus.onTrip.value, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [driverId],
      );
    });

    return (await getTripById(id))!;
  }

  @override
  Future<Trip> completeTrip(int id, {required int endOdometer}) async {
    if (endOdometer < 0) {
      throw const TripException('End odometer cannot be negative.');
    }
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await _getRawTrip(txn, id);
      if (existing == null) {
        throw const TripException('Trip not found.');
      }
      final status = TripStatus.fromValue(existing['status']! as String);
      if (status != TripStatus.inProgress) {
        throw const TripException(
          'Only in-progress trips can be marked as completed.',
        );
      }

      final startOdo = (existing['start_odometer'] as num?)?.toInt() ?? 0;
      if (endOdometer < startOdo) {
        throw TripException(
          'End odometer ($endOdometer km) cannot be less than start odometer ($startOdo km).',
        );
      }

      final vehicleId = existing['vehicle_id']! as int;
      final driverId = existing['driver_id']! as int;
      final vehicleRows = await txn.query(
        'vehicles',
        columns: ['odometer_km'],
        where: 'id = ?',
        whereArgs: [vehicleId],
        limit: 1,
      );
      final currentVehicleOdo = vehicleRows.isEmpty
          ? 0
          : (vehicleRows.first['odometer_km'] as num?)?.toInt() ?? 0;
      final updatedVehicleOdo = endOdometer > currentVehicleOdo
          ? endOdometer
          : currentVehicleOdo;

      final now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'trips',
        {
          'status': TripStatus.completed.value,
          'completed_at': now,
          'end_odometer': endOdometer,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.update(
        'vehicles',
        {
          'status': VehicleStatus.available.value,
          'odometer_km': updatedVehicleOdo,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [vehicleId],
      );
      await txn.update(
        'drivers',
        {'status': DriverStatus.available.value, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [driverId],
      );
    });

    return (await getTripById(id))!;
  }

  @override
  Future<Trip> cancelTrip(int id) async {
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await _getRawTrip(txn, id);
      if (existing == null) {
        throw const TripException('Trip not found.');
      }
      final status = TripStatus.fromValue(existing['status']! as String);
      if (status == TripStatus.completed || status == TripStatus.cancelled) {
        throw const TripException(
          'Completed or already cancelled trips cannot be cancelled.',
        );
      }

      final now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'trips',
        {'status': TripStatus.cancelled.value, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );

      if (status == TripStatus.inProgress) {
        final vehicleId = existing['vehicle_id']! as int;
        final driverId = existing['driver_id']! as int;
        await txn.update(
          'vehicles',
          {'status': VehicleStatus.available.value, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [vehicleId],
        );
        await txn.update(
          'drivers',
          {'status': DriverStatus.available.value, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [driverId],
        );
      }
    });

    return (await getTripById(id))!;
  }

  void _validateInput(TripInput input) {
    if (input.origin.trim().isEmpty) {
      throw const TripException('Origin is required.');
    }
    if (input.destination.trim().isEmpty) {
      throw const TripException('Destination is required.');
    }
    if (DateTime.tryParse(input.scheduledAt.trim()) == null) {
      throw const TripException('Enter a valid scheduled date and time.');
    }
    if (input.startOdometer != null && input.startOdometer! < 0) {
      throw const TripException('Start odometer cannot be negative.');
    }
  }

  Future<Map<String, Object?>?> _getRawTrip(
    DatabaseExecutor txn,
    int id,
  ) async {
    final rows = await txn.query(
      'trips',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> _validateAssignment(
    DatabaseExecutor txn, {
    required int vehicleId,
    required int driverId,
    int? excludeTripId,
  }) async {
    final vehicleRows = await txn.query(
      'vehicles',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [vehicleId],
      limit: 1,
    );
    if (vehicleRows.isEmpty) {
      throw const TripException('Selected vehicle is unavailable or archived.');
    }
    final vehicleStatus = VehicleStatus.fromValue(
      vehicleRows.first['status']! as String,
    );
    if (vehicleStatus == VehicleStatus.maintenance ||
        vehicleStatus == VehicleStatus.inactive) {
      throw TripException(
        'Vehicle in "${vehicleStatus.label}" status cannot be assigned.',
      );
    }

    final vehicleConflict = Sqflite.firstIntValue(
      await txn.rawQuery(
        '''
        SELECT COUNT(*)
        FROM trips
        WHERE vehicle_id = ?
          AND deleted_at IS NULL
          AND status IN ('scheduled', 'in_progress')
          AND id != ?
        ''',
        [vehicleId, excludeTripId ?? -1],
      ),
    );
    if ((vehicleConflict ?? 0) > 0) {
      throw const TripException(
        'Selected vehicle already has an active or scheduled trip.',
      );
    }

    final driverRows = await txn.query(
      'drivers',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [driverId],
      limit: 1,
    );
    if (driverRows.isEmpty) {
      throw const TripException('Selected driver is unavailable or archived.');
    }
    final driverStatus = DriverStatus.fromValue(
      driverRows.first['status']! as String,
    );
    if (driverStatus == DriverStatus.inactive ||
        driverStatus == DriverStatus.offDuty) {
      throw TripException(
        'Driver with "${driverStatus.label}" status cannot be assigned.',
      );
    }

    final driverConflict = Sqflite.firstIntValue(
      await txn.rawQuery(
        '''
        SELECT COUNT(*)
        FROM trips
        WHERE driver_id = ?
          AND deleted_at IS NULL
          AND status IN ('scheduled', 'in_progress')
          AND id != ?
        ''',
        [driverId, excludeTripId ?? -1],
      ),
    );
    if ((driverConflict ?? 0) > 0) {
      throw const TripException(
        'Selected driver already has an active or scheduled trip.',
      );
    }

    return (vehicleRows.first['odometer_km'] as num?)?.toInt() ?? 0;
  }

  Future<String> _generateTripCode(DatabaseExecutor txn) async {
    final year = DateTime.now().year;
    final prefix = 'TRP-$year-';
    final rows = await txn.rawQuery(
      'SELECT trip_code FROM trips WHERE trip_code LIKE ? ORDER BY id DESC LIMIT 1',
      ['$prefix%'],
    );
    var nextSeq = 1;
    if (rows.isNotEmpty) {
      final lastCode = rows.first['trip_code']! as String;
      final suffix = lastCode.replaceFirst(prefix, '');
      nextSeq = (int.tryParse(suffix) ?? 0) + 1;
    }
    return '$prefix${nextSeq.toString().padLeft(3, '0')}';
  }

  String? _cleanOptional(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
