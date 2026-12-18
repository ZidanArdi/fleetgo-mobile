import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/expense.dart';
import '../domain/expense_repository.dart';

class SqliteExpenseRepository implements ExpenseRepository {
  SqliteExpenseRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  static const String _selectWithJoins = '''
    SELECT
      e.*,
      v.plate_number AS vehicle_plate,
      v.brand AS vehicle_brand,
      v.model AS vehicle_model,
      v.deleted_at AS vehicle_deleted_at,
      t.trip_code AS trip_code
    FROM expenses e
    LEFT JOIN vehicles v ON v.id = e.vehicle_id
    LEFT JOIN trips t ON t.id = e.trip_id
  ''';

  @override
  Future<List<Expense>> fetchExpenses({
    String? search,
    ExpenseCategory? category,
    int? vehicleId,
    String? datePrefix,
  }) async {
    final db = await appDatabase.database;
    final (whereSql, args) = _buildWhereClause(
      search: search,
      category: category,
      vehicleId: vehicleId,
      datePrefix: datePrefix,
    );

    final rows = await db.rawQuery('''
      $_selectWithJoins
      WHERE $whereSql
      ORDER BY e.expense_date DESC, e.id DESC
    ''', args);

    return rows.map(Expense.fromMap).toList();
  }

  @override
  Future<ExpenseSummary> fetchSummary({
    String? search,
    ExpenseCategory? category,
    int? vehicleId,
    String? datePrefix,
  }) async {
    final db = await appDatabase.database;
    final (whereSql, args) = _buildWhereClause(
      search: search,
      category: category,
      vehicleId: vehicleId,
      datePrefix: datePrefix,
    );

    final rows = await db.rawQuery('''
      SELECT
        e.category AS category,
        COUNT(*) AS item_count,
        COALESCE(SUM(e.amount), 0) AS total_amount
      FROM expenses e
      LEFT JOIN vehicles v ON v.id = e.vehicle_id
      LEFT JOIN trips t ON t.id = e.trip_id
      WHERE $whereSql
      GROUP BY e.category
    ''', args);

    var count = 0;
    var total = 0.0;
    final byCategory = <ExpenseCategory, double>{};
    for (final row in rows) {
      final cat = ExpenseCategory.fromValue(row['category']! as String);
      final itemCount = (row['item_count'] as num?)?.toInt() ?? 0;
      final amount = (row['total_amount'] as num?)?.toDouble() ?? 0;
      count += itemCount;
      total += amount;
      byCategory[cat] = (byCategory[cat] ?? 0) + amount;
    }

    return ExpenseSummary(
      expenseCount: count,
      totalAmount: total,
      totalsByCategory: byCategory,
    );
  }

  @override
  Future<Expense?> getExpenseById(int id) async {
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      '''
      $_selectWithJoins
      WHERE e.id = ? AND e.deleted_at IS NULL
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return Expense.fromMap(rows.first);
  }

  @override
  Future<Expense> createExpense(ExpenseInput input) async {
    _validateInput(input);
    final db = await appDatabase.database;

    final id = await db.transaction((txn) async {
      final resolvedVehicleId = await _validateReferences(
        txn,
        vehicleId: input.vehicleId,
        tripId: input.tripId,
        allowArchivedVehicle: false,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      return txn.insert('expenses', {
        'vehicle_id': resolvedVehicleId,
        'trip_id': input.tripId,
        'category': input.category.value,
        'amount': input.amount,
        'expense_date': input.expenseDate.trim(),
        'description': _cleanOptional(input.description),
        'receipt_ref': _cleanOptional(input.receiptRef),
        'created_at': now,
        'updated_at': now,
      });
    });

    return (await getExpenseById(id))!;
  }

  @override
  Future<Expense> updateExpense(int id, ExpenseInput input) async {
    _validateInput(input);
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existingRows = await txn.query(
        'expenses',
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
        limit: 1,
      );
      if (existingRows.isEmpty) {
        throw const ExpenseException('Expense record not found.');
      }
      final prevVehicleId = existingRows.first['vehicle_id'] as int?;

      final resolvedVehicleId = await _validateReferences(
        txn,
        vehicleId: input.vehicleId,
        tripId: input.tripId,
        allowArchivedVehicle:
            input.vehicleId != null && input.vehicleId == prevVehicleId,
      );

      final now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'expenses',
        {
          'vehicle_id': resolvedVehicleId,
          'trip_id': input.tripId,
          'category': input.category.value,
          'amount': input.amount,
          'expense_date': input.expenseDate.trim(),
          'description': _cleanOptional(input.description),
          'receipt_ref': _cleanOptional(input.receiptRef),
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });

    return (await getExpenseById(id))!;
  }

  @override
  Future<void> deleteExpense(int id) async {
    final db = await appDatabase.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final affected = await db.update(
      'expenses',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    if (affected == 0) {
      throw const ExpenseException('Expense record not found.');
    }
  }

  (String, List<Object?>) _buildWhereClause({
    String? search,
    ExpenseCategory? category,
    int? vehicleId,
    String? datePrefix,
  }) {
    final where = <String>['e.deleted_at IS NULL'];
    final args = <Object?>[];

    if (category != null) {
      where.add('e.category = ?');
      args.add(category.value);
    }
    if (vehicleId != null) {
      where.add('e.vehicle_id = ?');
      args.add(vehicleId);
    }
    final date = datePrefix?.trim() ?? '';
    if (date.isNotEmpty) {
      where.add('e.expense_date LIKE ?');
      args.add('$date%');
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      final pattern = '%${query.toLowerCase()}%';
      where.add(
        '(LOWER(e.category) LIKE ? OR LOWER(COALESCE(e.description, \'\')) LIKE ? OR LOWER(COALESCE(e.receipt_ref, \'\')) LIKE ? OR LOWER(COALESCE(v.plate_number, \'\')) LIKE ? OR LOWER(COALESCE(t.trip_code, \'\')) LIKE ?)',
      );
      args.addAll([pattern, pattern, pattern, pattern, pattern]);
    }

    return (where.join(' AND '), args);
  }

  void _validateInput(ExpenseInput input) {
    if (input.amount <= 0) {
      throw const ExpenseException('Expense amount must be greater than 0.');
    }
    if (DateTime.tryParse(input.expenseDate.trim()) == null) {
      throw const ExpenseException('Enter a valid expense date.');
    }
  }

  Future<int?> _validateReferences(
    DatabaseExecutor txn, {
    int? vehicleId,
    int? tripId,
    required bool allowArchivedVehicle,
  }) async {
    var resolvedVehicleId = vehicleId;

    if (vehicleId != null) {
      final vehicleRows = await txn.query(
        'vehicles',
        where: 'id = ?',
        whereArgs: [vehicleId],
        limit: 1,
      );
      if (vehicleRows.isEmpty) {
        throw const ExpenseException('Selected vehicle does not exist.');
      }
      final vehicle = Vehicle.fromMap(vehicleRows.first);
      if (!allowArchivedVehicle &&
          (vehicle.isArchived || vehicle.status == VehicleStatus.inactive)) {
        throw const ExpenseException(
          'Archived or inactive vehicles cannot receive new expenses.',
        );
      }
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
        throw const ExpenseException('Selected trip does not exist.');
      }
      final tripVehicleId = tripRows.first['vehicle_id']! as int;
      if (resolvedVehicleId != null && resolvedVehicleId != tripVehicleId) {
        throw const ExpenseException(
          'Selected trip does not match the selected vehicle.',
        );
      }
      resolvedVehicleId ??= tripVehicleId;
    }

    return resolvedVehicleId;
  }

  String? _cleanOptional(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
