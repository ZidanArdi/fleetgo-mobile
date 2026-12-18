import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/maintenance_record.dart';
import '../domain/maintenance_repository.dart';

class SqliteMaintenanceRepository implements MaintenanceRepository {
  SqliteMaintenanceRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  static const String _selectWithJoins = '''
    SELECT
      m.*,
      v.plate_number AS vehicle_plate,
      v.brand AS vehicle_brand,
      v.model AS vehicle_model,
      v.deleted_at AS vehicle_deleted_at
    FROM maintenance_records m
    INNER JOIN vehicles v ON v.id = m.vehicle_id
  ''';

  @override
  Future<List<MaintenanceRecord>> fetchRecords({
    String? search,
    MaintenanceStatus? status,
    int? vehicleId,
  }) async {
    final db = await appDatabase.database;
    final (whereSql, args) = _buildWhereClause(
      search: search,
      status: status,
      vehicleId: vehicleId,
    );

    final rows = await db.rawQuery('''
      $_selectWithJoins
      WHERE $whereSql
      ORDER BY
        CASE m.status
          WHEN 'in_progress' THEN 0
          WHEN 'scheduled' THEN 1
          WHEN 'completed' THEN 2
          ELSE 3
        END ASC,
        m.service_date DESC,
        m.id DESC
    ''', args);

    return rows.map(MaintenanceRecord.fromMap).toList();
  }

  @override
  Future<MaintenanceSummary> fetchSummary({
    String? search,
    MaintenanceStatus? status,
    int? vehicleId,
  }) async {
    final db = await appDatabase.database;
    final (whereSql, args) = _buildWhereClause(
      search: search,
      status: status,
      vehicleId: vehicleId,
    );

    final rows = await db.rawQuery('''
      SELECT
        COUNT(*) AS record_count,
        COALESCE(SUM(CASE WHEN m.status != 'cancelled' THEN m.cost ELSE 0 END), 0) AS total_cost,
        SUM(CASE WHEN m.status = 'scheduled' THEN 1 ELSE 0 END) AS scheduled_count,
        SUM(CASE WHEN m.status = 'in_progress' THEN 1 ELSE 0 END) AS in_progress_count,
        SUM(CASE WHEN m.status = 'completed' THEN 1 ELSE 0 END) AS completed_count
      FROM maintenance_records m
      INNER JOIN vehicles v ON v.id = m.vehicle_id
      WHERE $whereSql
    ''', args);

    final row = rows.first;
    return MaintenanceSummary(
      recordCount: (row['record_count'] as num?)?.toInt() ?? 0,
      totalCost: (row['total_cost'] as num?)?.toDouble() ?? 0,
      scheduledCount: (row['scheduled_count'] as num?)?.toInt() ?? 0,
      inProgressCount: (row['in_progress_count'] as num?)?.toInt() ?? 0,
      completedCount: (row['completed_count'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<MaintenanceRecord?> getRecordById(int id) async {
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      '''
      $_selectWithJoins
      WHERE m.id = ? AND m.deleted_at IS NULL
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return MaintenanceRecord.fromMap(rows.first);
  }

  @override
  Future<MaintenanceRecord> createRecord(MaintenanceInput input) async {
    _validateInput(input);
    final db = await appDatabase.database;

    final id = await db.transaction((txn) async {
      await _validateVehicleForWrite(
        txn,
        vehicleId: input.vehicleId,
        targetStatus: input.status,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      final recordId = await txn.insert('maintenance_records', {
        'vehicle_id': input.vehicleId,
        'service_type': input.serviceType.trim(),
        'description': _cleanOptional(input.description),
        'service_date': input.serviceDate.trim(),
        'odometer_km': input.odometerKm,
        'workshop': _cleanOptional(input.workshop),
        'next_service_date': _cleanOptional(input.nextServiceDate),
        'cost': input.cost,
        'status': input.status.value,
        'created_at': now,
        'updated_at': now,
      });

      await _syncVehicleAfterWrite(
        txn,
        vehicleId: input.vehicleId,
        newStatus: input.status,
        odometerKm: input.odometerKm,
        recordId: recordId,
        now: now,
      );

      return recordId;
    });

    return (await getRecordById(id))!;
  }

  @override
  Future<MaintenanceRecord> updateRecord(int id, MaintenanceInput input) async {
    _validateInput(input);
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await _getRawRecord(txn, id);
      if (existing == null) {
        throw const MaintenanceException('Maintenance record not found.');
      }
      final prevVehicleId = existing['vehicle_id']! as int;
      final prevStatus = MaintenanceStatus.fromValue(
        existing['status']! as String,
      );

      await _validateVehicleForWrite(
        txn,
        vehicleId: input.vehicleId,
        targetStatus: input.status,
        allowArchivedIfSameVehicle: prevVehicleId == input.vehicleId,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'maintenance_records',
        {
          'vehicle_id': input.vehicleId,
          'service_type': input.serviceType.trim(),
          'description': _cleanOptional(input.description),
          'service_date': input.serviceDate.trim(),
          'odometer_km': input.odometerKm,
          'workshop': _cleanOptional(input.workshop),
          'next_service_date': _cleanOptional(input.nextServiceDate),
          'cost': input.cost,
          'status': input.status.value,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      if (prevStatus == MaintenanceStatus.inProgress &&
          (prevVehicleId != input.vehicleId ||
              input.status != MaintenanceStatus.inProgress)) {
        await _releaseVehicleIfNoOtherMaintenance(
          txn,
          vehicleId: prevVehicleId,
          excludeRecordId: id,
          now: now,
        );
      }

      await _syncVehicleAfterWrite(
        txn,
        vehicleId: input.vehicleId,
        newStatus: input.status,
        odometerKm: input.odometerKm,
        recordId: id,
        now: now,
      );
    });

    return (await getRecordById(id))!;
  }

  @override
  Future<MaintenanceRecord> updateStatus(
    int id,
    MaintenanceStatus status,
  ) async {
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await _getRawRecord(txn, id);
      if (existing == null) {
        throw const MaintenanceException('Maintenance record not found.');
      }
      final prevStatus = MaintenanceStatus.fromValue(
        existing['status']! as String,
      );
      if (prevStatus == status) return;

      final vehicleId = existing['vehicle_id']! as int;
      final odometerKm = (existing['odometer_km'] as num?)?.toInt() ?? 0;

      if (status == MaintenanceStatus.inProgress) {
        await _validateVehicleForWrite(
          txn,
          vehicleId: vehicleId,
          targetStatus: status,
          allowArchivedIfSameVehicle: true,
        );
      }

      final now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'maintenance_records',
        {'status': status.value, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );

      if (prevStatus == MaintenanceStatus.inProgress &&
          status != MaintenanceStatus.inProgress) {
        await _releaseVehicleIfNoOtherMaintenance(
          txn,
          vehicleId: vehicleId,
          excludeRecordId: id,
          now: now,
        );
      } else if (status == MaintenanceStatus.inProgress) {
        await _syncVehicleAfterWrite(
          txn,
          vehicleId: vehicleId,
          newStatus: status,
          odometerKm: odometerKm,
          recordId: id,
          now: now,
        );
      }
    });

    return (await getRecordById(id))!;
  }

  @override
  Future<void> deleteRecord(int id) async {
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await _getRawRecord(txn, id);
      if (existing == null) {
        throw const MaintenanceException('Maintenance record not found.');
      }
      final prevStatus = MaintenanceStatus.fromValue(
        existing['status']! as String,
      );
      final vehicleId = existing['vehicle_id']! as int;
      final now = DateTime.now().toUtc().toIso8601String();

      await txn.update(
        'maintenance_records',
        {'deleted_at': now, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );

      if (prevStatus == MaintenanceStatus.inProgress) {
        await _releaseVehicleIfNoOtherMaintenance(
          txn,
          vehicleId: vehicleId,
          excludeRecordId: id,
          now: now,
        );
      }
    });
  }

  (String, List<Object?>) _buildWhereClause({
    String? search,
    MaintenanceStatus? status,
    int? vehicleId,
  }) {
    final where = <String>['m.deleted_at IS NULL'];
    final args = <Object?>[];

    if (status != null) {
      where.add('m.status = ?');
      args.add(status.value);
    }
    if (vehicleId != null) {
      where.add('m.vehicle_id = ?');
      args.add(vehicleId);
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      final pattern = '%${query.toLowerCase()}%';
      where.add(
        '(LOWER(m.service_type) LIKE ? OR LOWER(COALESCE(m.workshop, \'\')) LIKE ? OR LOWER(COALESCE(m.description, \'\')) LIKE ? OR LOWER(v.plate_number) LIKE ?)',
      );
      args.addAll([pattern, pattern, pattern, pattern]);
    }

    return (where.join(' AND '), args);
  }

  void _validateInput(MaintenanceInput input) {
    if (input.serviceType.trim().isEmpty) {
      throw const MaintenanceException('Service type is required.');
    }
    final serviceDt = DateTime.tryParse(input.serviceDate.trim());
    if (serviceDt == null) {
      throw const MaintenanceException('Enter a valid service date.');
    }
    final nextStr = input.nextServiceDate?.trim() ?? '';
    if (nextStr.isNotEmpty) {
      final nextDt = DateTime.tryParse(nextStr);
      if (nextDt == null) {
        throw const MaintenanceException('Enter a valid next service date.');
      }
      final serviceDay = DateTime(
        serviceDt.year,
        serviceDt.month,
        serviceDt.day,
      );
      final nextDay = DateTime(nextDt.year, nextDt.month, nextDt.day);
      if (nextDay.isBefore(serviceDay)) {
        throw const MaintenanceException(
          'Next service date cannot be earlier than service date.',
        );
      }
    }
    if (input.odometerKm < 0) {
      throw const MaintenanceException('Odometer cannot be negative.');
    }
    if (input.cost < 0) {
      throw const MaintenanceException('Maintenance cost cannot be negative.');
    }
  }

  Future<Map<String, Object?>?> _getRawRecord(
    DatabaseExecutor txn,
    int id,
  ) async {
    final rows = await txn.query(
      'maintenance_records',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> _validateVehicleForWrite(
    DatabaseExecutor txn, {
    required int vehicleId,
    required MaintenanceStatus targetStatus,
    bool allowArchivedIfSameVehicle = false,
  }) async {
    final rows = await txn.query(
      'vehicles',
      where: 'id = ?',
      whereArgs: [vehicleId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const MaintenanceException('Selected vehicle does not exist.');
    }
    final vehicle = Vehicle.fromMap(rows.first);
    if (!allowArchivedIfSameVehicle &&
        (vehicle.isArchived || vehicle.status == VehicleStatus.inactive)) {
      throw const MaintenanceException(
        'Archived or inactive vehicles cannot receive new maintenance records.',
      );
    }

    if (targetStatus == MaintenanceStatus.inProgress) {
      if (vehicle.isArchived || vehicle.status == VehicleStatus.inactive) {
        throw const MaintenanceException(
          'Inactive or archived vehicles cannot enter active maintenance.',
        );
      }
      final activeTrips = Sqflite.firstIntValue(
        await txn.rawQuery(
          "SELECT COUNT(*) FROM trips WHERE vehicle_id = ? AND status = 'in_progress' AND deleted_at IS NULL",
          [vehicleId],
        ),
      );
      if ((activeTrips ?? 0) > 0) {
        throw const MaintenanceException(
          'Vehicle is currently on an in-progress trip and cannot start maintenance.',
        );
      }
    }
  }

  Future<void> _syncVehicleAfterWrite(
    DatabaseExecutor txn, {
    required int vehicleId,
    required MaintenanceStatus newStatus,
    required int odometerKm,
    required int recordId,
    required String now,
  }) async {
    final rows = await txn.query(
      'vehicles',
      columns: ['odometer_km', 'status', 'deleted_at'],
      where: 'id = ?',
      whereArgs: [vehicleId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final row = rows.first;
    final currentOdo = (row['odometer_km'] as num?)?.toInt() ?? 0;
    final currentStatus = VehicleStatus.fromValue(row['status']! as String);
    final isArchived = row['deleted_at'] != null;

    final updates = <String, Object?>{};
    if (newStatus != MaintenanceStatus.cancelled && odometerKm > currentOdo) {
      updates['odometer_km'] = odometerKm;
    }
    if (!isArchived &&
        newStatus == MaintenanceStatus.inProgress &&
        currentStatus != VehicleStatus.maintenance) {
      updates['status'] = VehicleStatus.maintenance.value;
    }

    if (updates.isNotEmpty) {
      updates['updated_at'] = now;
      await txn.update(
        'vehicles',
        updates,
        where: 'id = ?',
        whereArgs: [vehicleId],
      );
    }
  }

  Future<void> _releaseVehicleIfNoOtherMaintenance(
    DatabaseExecutor txn, {
    required int vehicleId,
    required int excludeRecordId,
    required String now,
  }) async {
    final otherMaintenance = Sqflite.firstIntValue(
      await txn.rawQuery(
        "SELECT COUNT(*) FROM maintenance_records WHERE vehicle_id = ? AND status = 'in_progress' AND deleted_at IS NULL AND id != ?",
        [vehicleId, excludeRecordId],
      ),
    );
    if ((otherMaintenance ?? 0) > 0) return;

    final activeTrips = Sqflite.firstIntValue(
      await txn.rawQuery(
        "SELECT COUNT(*) FROM trips WHERE vehicle_id = ? AND status = 'in_progress' AND deleted_at IS NULL",
        [vehicleId],
      ),
    );
    if ((activeTrips ?? 0) > 0) return;

    await txn.update(
      'vehicles',
      {'status': VehicleStatus.available.value, 'updated_at': now},
      where: 'id = ? AND deleted_at IS NULL AND status = ?',
      whereArgs: [vehicleId, VehicleStatus.maintenance.value],
    );
  }

  String? _cleanOptional(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
