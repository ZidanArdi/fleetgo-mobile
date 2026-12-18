import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/fuel_repository.dart';
import '../domain/fuel_transaction.dart';

class SqliteFuelRepository implements FuelRepository {
  SqliteFuelRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  static const String _selectWithJoins = '''
    SELECT
      f.*,
      v.plate_number AS vehicle_plate,
      v.brand AS vehicle_brand,
      v.model AS vehicle_model,
      v.deleted_at AS vehicle_deleted_at,
      t.trip_code AS trip_code
    FROM fuel_transactions f
    INNER JOIN vehicles v ON v.id = f.vehicle_id
    LEFT JOIN trips t ON t.id = f.trip_id
  ''';

  @override
  Future<List<FuelTransaction>> fetchTransactions({
    String? search,
    int? vehicleId,
    String? fuelType,
    String? datePrefix,
  }) async {
    final db = await appDatabase.database;
    final (whereSql, args) = _buildWhereClause(
      search: search,
      vehicleId: vehicleId,
      fuelType: fuelType,
      datePrefix: datePrefix,
    );

    final rows = await db.rawQuery('''
      $_selectWithJoins
      WHERE $whereSql
      ORDER BY f.filled_at DESC, f.id DESC
    ''', args);

    return rows.map(FuelTransaction.fromMap).toList();
  }

  @override
  Future<FuelSummary> fetchSummary({
    String? search,
    int? vehicleId,
    String? fuelType,
    String? datePrefix,
  }) async {
    final db = await appDatabase.database;
    final (whereSql, args) = _buildWhereClause(
      search: search,
      vehicleId: vehicleId,
      fuelType: fuelType,
      datePrefix: datePrefix,
    );

    final rows = await db.rawQuery('''
      SELECT
        COUNT(*) AS tx_count,
        COALESCE(SUM(f.liters), 0) AS total_liters,
        COALESCE(SUM(f.total_cost), 0) AS total_cost
      FROM fuel_transactions f
      INNER JOIN vehicles v ON v.id = f.vehicle_id
      LEFT JOIN trips t ON t.id = f.trip_id
      WHERE $whereSql
    ''', args);

    final row = rows.first;
    return FuelSummary(
      transactionCount: (row['tx_count'] as num?)?.toInt() ?? 0,
      totalLiters: (row['total_liters'] as num?)?.toDouble() ?? 0,
      totalCost: (row['total_cost'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  Future<FuelTransaction?> getTransactionById(int id) async {
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      '''
      $_selectWithJoins
      WHERE f.id = ? AND f.deleted_at IS NULL
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return FuelTransaction.fromMap(rows.first);
  }

  @override
  Future<FuelTransaction> createTransaction(FuelTransactionInput input) async {
    _validateInput(input);
    final db = await appDatabase.database;

    final id = await db.transaction((txn) async {
      await _validateReferences(
        txn,
        vehicleId: input.vehicleId,
        tripId: input.tripId,
        allowArchivedVehicle: false,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      final totalCost = input.computedTotalCost;
      final txId = await txn.insert('fuel_transactions', {
        'vehicle_id': input.vehicleId,
        'trip_id': input.tripId,
        'fuel_type': input.fuelType.trim(),
        'liters': input.liters,
        'price_per_liter': input.pricePerLiter,
        'total_cost': totalCost,
        'odometer_km': input.odometerKm,
        'filled_at': input.filledAt.trim(),
        'notes': _cleanOptional(input.notes),
        'created_at': now,
        'updated_at': now,
      });

      await _syncVehicleOdometer(txn, input.vehicleId, input.odometerKm, now);
      return txId;
    });

    return (await getTransactionById(id))!;
  }

  @override
  Future<FuelTransaction> updateTransaction(
    int id,
    FuelTransactionInput input,
  ) async {
    _validateInput(input);
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existingRows = await txn.query(
        'fuel_transactions',
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
        limit: 1,
      );
      if (existingRows.isEmpty) {
        throw const FuelException('Fuel transaction not found.');
      }
      final prevVehicleId = existingRows.first['vehicle_id']! as int;

      await _validateReferences(
        txn,
        vehicleId: input.vehicleId,
        tripId: input.tripId,
        allowArchivedVehicle: prevVehicleId == input.vehicleId,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      final totalCost = input.computedTotalCost;
      await txn.update(
        'fuel_transactions',
        {
          'vehicle_id': input.vehicleId,
          'trip_id': input.tripId,
          'fuel_type': input.fuelType.trim(),
          'liters': input.liters,
          'price_per_liter': input.pricePerLiter,
          'total_cost': totalCost,
          'odometer_km': input.odometerKm,
          'filled_at': input.filledAt.trim(),
          'notes': _cleanOptional(input.notes),
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _syncVehicleOdometer(txn, input.vehicleId, input.odometerKm, now);
    });

    return (await getTransactionById(id))!;
  }

  @override
  Future<void> deleteTransaction(int id) async {
    final db = await appDatabase.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final affected = await db.update(
      'fuel_transactions',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    if (affected == 0) {
      throw const FuelException('Fuel transaction not found.');
    }
  }

  (String, List<Object?>) _buildWhereClause({
    String? search,
    int? vehicleId,
    String? fuelType,
    String? datePrefix,
  }) {
    final where = <String>['f.deleted_at IS NULL'];
    final args = <Object?>[];

    if (vehicleId != null) {
      where.add('f.vehicle_id = ?');
      args.add(vehicleId);
    }
    final type = fuelType?.trim() ?? '';
    if (type.isNotEmpty) {
      where.add('LOWER(f.fuel_type) = ?');
      args.add(type.toLowerCase());
    }
    final date = datePrefix?.trim() ?? '';
    if (date.isNotEmpty) {
      where.add('f.filled_at LIKE ?');
      args.add('$date%');
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      final pattern = '%${query.toLowerCase()}%';
      where.add(
        '(LOWER(v.plate_number) LIKE ? OR LOWER(f.fuel_type) LIKE ? OR LOWER(COALESCE(t.trip_code, \'\')) LIKE ? OR LOWER(COALESCE(f.notes, \'\')) LIKE ?)',
      );
      args.addAll([pattern, pattern, pattern, pattern]);
    }

    return (where.join(' AND '), args);
  }

  void _validateInput(FuelTransactionInput input) {
    if (input.fuelType.trim().isEmpty) {
      throw const FuelException('Fuel type is required.');
    }
    if (input.liters <= 0) {
      throw const FuelException('Fuel volume (liters) must be greater than 0.');
    }
    if (input.pricePerLiter <= 0) {
      throw const FuelException('Price per liter must be greater than 0.');
    }
    if (input.odometerKm < 0) {
      throw const FuelException('Odometer cannot be negative.');
    }
    if (DateTime.tryParse(input.filledAt.trim()) == null) {
      throw const FuelException('Enter a valid refill date.');
    }
  }

  Future<void> _validateReferences(
    DatabaseExecutor txn, {
    required int vehicleId,
    int? tripId,
    required bool allowArchivedVehicle,
  }) async {
    final vehicleRows = await txn.query(
      'vehicles',
      where: 'id = ?',
      whereArgs: [vehicleId],
      limit: 1,
    );
    if (vehicleRows.isEmpty) {
      throw const FuelException('Selected vehicle does not exist.');
    }
    final vehicle = Vehicle.fromMap(vehicleRows.first);
    if (!allowArchivedVehicle &&
        (vehicle.isArchived || vehicle.status == VehicleStatus.inactive)) {
      throw const FuelException(
        'Archived or inactive vehicles cannot receive new fuel logs.',
      );
    }

    if (tripId != null) {
      final tripRows = await txn.query(
        'trips',
        columns: ['id', 'vehicle_id'],
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty) {
        throw const FuelException('Selected trip does not exist.');
      }
      final tripVehicleId = tripRows.first['vehicle_id']! as int;
      if (tripVehicleId != vehicleId) {
        throw const FuelException(
          'Selected trip does not match the selected vehicle.',
        );
      }
    }
  }

  Future<void> _syncVehicleOdometer(
    DatabaseExecutor txn,
    int vehicleId,
    int odometerKm,
    String now,
  ) async {
    final rows = await txn.query(
      'vehicles',
      columns: ['odometer_km'],
      where: 'id = ?',
      whereArgs: [vehicleId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final current = (rows.first['odometer_km'] as num?)?.toInt() ?? 0;
    if (odometerKm > current) {
      await txn.update(
        'vehicles',
        {'odometer_km': odometerKm, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [vehicleId],
      );
    }
  }

  String? _cleanOptional(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
