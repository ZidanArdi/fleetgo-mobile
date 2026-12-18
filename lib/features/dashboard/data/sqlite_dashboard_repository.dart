import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/dashboard_repository.dart';
import '../domain/dashboard_summary.dart';

class SqliteDashboardRepository implements DashboardRepository {
  SqliteDashboardRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  @override
  Future<DashboardSummary> fetchSummary({
    DashboardPeriod period = DashboardPeriod.all,
    int? restrictToDriverUserId,
  }) async {
    final db = await appDatabase.database;
    final startDate = period.startDatePrefix();

    final vehicleRows = await db.rawQuery('''
      SELECT
        COUNT(*) AS total,
        SUM(CASE WHEN status = 'available' THEN 1 ELSE 0 END) AS available_cnt,
        SUM(CASE WHEN status = 'in_use' THEN 1 ELSE 0 END) AS in_use_cnt,
        SUM(CASE WHEN status = 'maintenance' THEN 1 ELSE 0 END) AS maint_cnt,
        SUM(CASE WHEN status = 'inactive' THEN 1 ELSE 0 END) AS inactive_cnt
      FROM vehicles
      WHERE deleted_at IS NULL
    ''');
    final vRow = vehicleRows.first;

    final totalDrivers = await _count(
      db,
      'SELECT COUNT(*) FROM drivers WHERE deleted_at IS NULL',
    );

    final tripWhere = <String>['t.deleted_at IS NULL'];
    final tripArgs = <Object?>[];
    if (startDate != null) {
      tripWhere.add('substr(t.scheduled_at, 1, 10) >= ?');
      tripArgs.add(startDate);
    }
    if (restrictToDriverUserId != null) {
      tripWhere.add(
        't.driver_id IN (SELECT id FROM drivers WHERE user_id = ?)',
      );
      tripArgs.add(restrictToDriverUserId);
    }

    final tripRows = await db.rawQuery('''
      SELECT
        SUM(CASE WHEN t.status = 'scheduled' THEN 1 ELSE 0 END) AS scheduled_cnt,
        SUM(CASE WHEN t.status = 'in_progress' THEN 1 ELSE 0 END) AS active_cnt,
        SUM(CASE WHEN t.status = 'completed' THEN 1 ELSE 0 END) AS completed_cnt,
        SUM(CASE WHEN t.status = 'cancelled' THEN 1 ELSE 0 END) AS cancelled_cnt
      FROM trips t
      WHERE ${tripWhere.join(' AND ')}
    ''', tripArgs);
    final tRow = tripRows.first;

    final maintWhere = <String>['deleted_at IS NULL', "status != 'cancelled'"];
    final maintArgs = <Object?>[];
    if (startDate != null) {
      maintWhere.add('substr(service_date, 1, 10) >= ?');
      maintArgs.add(startDate);
    }
    final maintRows = await db.rawQuery('''
      SELECT
        COUNT(*) AS maint_count,
        SUM(CASE WHEN status IN ('scheduled', 'in_progress') THEN 1 ELSE 0 END) AS active_maint_count,
        COALESCE(SUM(cost), 0) AS total_maint_cost
      FROM maintenance_records
      WHERE ${maintWhere.join(' AND ')}
    ''', maintArgs);
    final mRow = maintRows.first;

    final fuelWhere = <String>['deleted_at IS NULL'];
    final fuelArgs = <Object?>[];
    if (startDate != null) {
      fuelWhere.add('substr(filled_at, 1, 10) >= ?');
      fuelArgs.add(startDate);
    }
    final fuelRows = await db.rawQuery('''
      SELECT COALESCE(SUM(total_cost), 0) AS total_fuel_cost
      FROM fuel_transactions
      WHERE ${fuelWhere.join(' AND ')}
    ''', fuelArgs);

    final expenseWhere = <String>['deleted_at IS NULL'];
    final expenseArgs = <Object?>[];
    if (startDate != null) {
      expenseWhere.add('substr(expense_date, 1, 10) >= ?');
      expenseArgs.add(startDate);
    }
    final expenseRows = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total_expense_cost
      FROM expenses
      WHERE ${expenseWhere.join(' AND ')}
    ''', expenseArgs);

    return DashboardSummary(
      totalVehicles: (vRow['total'] as num?)?.toInt() ?? 0,
      availableVehicles: (vRow['available_cnt'] as num?)?.toInt() ?? 0,
      inUseVehicles: (vRow['in_use_cnt'] as num?)?.toInt() ?? 0,
      vehiclesInMaintenance: (vRow['maint_cnt'] as num?)?.toInt() ?? 0,
      inactiveVehicles: (vRow['inactive_cnt'] as num?)?.toInt() ?? 0,
      activeTrips: (tRow['active_cnt'] as num?)?.toInt() ?? 0,
      scheduledTrips: (tRow['scheduled_cnt'] as num?)?.toInt() ?? 0,
      completedTrips: (tRow['completed_cnt'] as num?)?.toInt() ?? 0,
      cancelledTrips: (tRow['cancelled_cnt'] as num?)?.toInt() ?? 0,
      totalDrivers: totalDrivers,
      maintenanceCount: (mRow['maint_count'] as num?)?.toInt() ?? 0,
      activeMaintenanceCount:
          (mRow['active_maint_count'] as num?)?.toInt() ?? 0,
      totalMaintenanceCost:
          (mRow['total_maint_cost'] as num?)?.toDouble() ?? 0.0,
      fuelCost: (fuelRows.first['total_fuel_cost'] as num?)?.toDouble() ?? 0.0,
      operationalExpenseCost:
          (expenseRows.first['total_expense_cost'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Future<int> _count(Database db, String sql) async {
    final result = await db.rawQuery(sql);
    return Sqflite.firstIntValue(result) ?? 0;
  }
}
