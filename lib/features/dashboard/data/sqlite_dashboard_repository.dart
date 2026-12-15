import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/dashboard_repository.dart';
import '../domain/dashboard_summary.dart';

class SqliteDashboardRepository implements DashboardRepository {
  SqliteDashboardRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  @override
  Future<DashboardSummary> fetchSummary() async {
    final db = await appDatabase.database;

    final totalVehicles = await _count(
      db,
      'SELECT COUNT(*) FROM vehicles WHERE deleted_at IS NULL',
    );
    final availableVehicles = await _count(
      db,
      "SELECT COUNT(*) FROM vehicles WHERE status = 'available' AND deleted_at IS NULL",
    );
    final vehiclesInMaintenance = await _count(
      db,
      "SELECT COUNT(*) FROM vehicles WHERE status = 'maintenance' AND deleted_at IS NULL",
    );
    final activeTrips = await _count(
      db,
      "SELECT COUNT(*) FROM trips WHERE status = 'in_progress' AND deleted_at IS NULL",
    );
    final totalDrivers = await _count(
      db,
      'SELECT COUNT(*) FROM drivers WHERE deleted_at IS NULL',
    );

    return DashboardSummary(
      totalVehicles: totalVehicles,
      availableVehicles: availableVehicles,
      vehiclesInMaintenance: vehiclesInMaintenance,
      activeTrips: activeTrips,
      totalDrivers: totalDrivers,
    );
  }

  Future<int> _count(Database db, String sql) async {
    final result = await db.rawQuery(sql);
    return Sqflite.firstIntValue(result) ?? 0;
  }
}
