import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';
import '../../drivers/domain/driver.dart';
import '../../expenses/domain/expense.dart';
import '../../maintenance/domain/maintenance_record.dart';
import '../../trips/domain/trip.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/report_models.dart';
import '../domain/report_repository.dart';

class SqliteReportRepository implements ReportRepository {
  SqliteReportRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  @override
  Future<OperationalReport> generateReport(ReportFilter filter) async {
    final db = await appDatabase.database;
    final generatedAt = AppFormatters.shortDateTime(
      DateTime.now().toIso8601String(),
    );
    final filterSummary = _describeFilter(filter);

    switch (filter.type) {
      case ReportType.vehicles:
        return _buildVehiclesReport(db, filter, generatedAt, filterSummary);
      case ReportType.trips:
        return _buildTripsReport(db, filter, generatedAt, filterSummary);
      case ReportType.drivers:
        return _buildDriversReport(db, filter, generatedAt, filterSummary);
      case ReportType.maintenance:
        return _buildMaintenanceReport(db, filter, generatedAt, filterSummary);
      case ReportType.fuel:
        return _buildFuelReport(db, filter, generatedAt, filterSummary);
      case ReportType.expenses:
        return _buildExpensesReport(db, filter, generatedAt, filterSummary);
    }
  }

  Future<OperationalReport> _buildVehiclesReport(
    Database db,
    ReportFilter filter,
    String generatedAt,
    String filterSummary,
  ) async {
    final where = <String>['deleted_at IS NULL'];
    final args = <Object?>[];
    if (filter.vehicleId != null) {
      where.add('id = ?');
      args.add(filter.vehicleId);
    }
    final rows = await db.query(
      'vehicles',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'plate_number ASC',
    );
    final vehicles = rows.map(Vehicle.fromMap).toList();

    final statusCounts = <VehicleStatus, int>{
      for (final s in VehicleStatus.values) s: 0,
    };
    var totalOdo = 0;
    for (final v in vehicles) {
      statusCounts[v.status] = (statusCounts[v.status] ?? 0) + 1;
      totalOdo += v.odometerKm;
    }

    return OperationalReport(
      type: ReportType.vehicles,
      title: ReportType.vehicles.label,
      generatedAt: generatedAt,
      filterSummary: filterSummary,
      summaryMetrics: [
        ReportMetric(label: 'Total Vehicles', value: '${vehicles.length}'),
        ReportMetric(
          label: 'Available',
          value: '${statusCounts[VehicleStatus.available] ?? 0}',
        ),
        ReportMetric(
          label: 'In Use / Maint.',
          value:
              '${(statusCounts[VehicleStatus.inUse] ?? 0) + (statusCounts[VehicleStatus.maintenance] ?? 0)}',
        ),
        ReportMetric(
          label: 'Combined Odometer',
          value: '${AppFormatters.number(totalOdo)} km',
        ),
      ],
      chartTitle: 'Vehicles by Status',
      chartSeries: [
        for (final s in VehicleStatus.values)
          ReportChartPoint(
            label: s.label,
            value: (statusCounts[s] ?? 0).toDouble(),
          ),
      ],
      columns: const ['Plate', 'Unit', 'Type', 'Status', 'Odometer', 'Tax Due'],
      rows: [
        for (final v in vehicles)
          [
            v.plateNumber,
            v.displayName,
            v.type,
            v.status.label,
            '${AppFormatters.number(v.odometerKm)} km',
            v.taxExpiryDate ?? '-',
          ],
      ],
      recordCount: vehicles.length,
      numericTotal: totalOdo.toDouble(),
    );
  }

  Future<OperationalReport> _buildTripsReport(
    Database db,
    ReportFilter filter,
    String generatedAt,
    String filterSummary,
  ) async {
    final where = <String>['t.deleted_at IS NULL'];
    final args = <Object?>[];
    _applyDateRange(
      where,
      args,
      't.scheduled_at',
      filter.startDate,
      filter.endDate,
    );
    if (filter.vehicleId != null) {
      where.add('t.vehicle_id = ?');
      args.add(filter.vehicleId);
    }
    if (filter.driverId != null) {
      where.add('t.driver_id = ?');
      args.add(filter.driverId);
    }

    final rows = await db.rawQuery('''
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
      WHERE ${where.join(' AND ')}
      ORDER BY t.scheduled_at DESC, t.id DESC
    ''', args);

    final trips = rows.map(Trip.fromMap).toList();
    final statusCounts = <TripStatus, int>{
      for (final s in TripStatus.values) s: 0,
    };
    var totalDistance = 0;
    for (final t in trips) {
      statusCounts[t.status] = (statusCounts[t.status] ?? 0) + 1;
      totalDistance += t.distanceKm ?? 0;
    }

    return OperationalReport(
      type: ReportType.trips,
      title: ReportType.trips.label,
      generatedAt: generatedAt,
      filterSummary: filterSummary,
      summaryMetrics: [
        ReportMetric(label: 'Total Trips', value: '${trips.length}'),
        ReportMetric(
          label: 'Completed',
          value: '${statusCounts[TripStatus.completed] ?? 0}',
        ),
        ReportMetric(
          label: 'Active / Sched.',
          value:
              '${(statusCounts[TripStatus.inProgress] ?? 0) + (statusCounts[TripStatus.scheduled] ?? 0)}',
        ),
        ReportMetric(
          label: 'Total Distance',
          value: '${AppFormatters.number(totalDistance)} km',
        ),
      ],
      chartTitle: 'Trips by Status',
      chartSeries: [
        for (final s in TripStatus.values)
          ReportChartPoint(
            label: s.label,
            value: (statusCounts[s] ?? 0).toDouble(),
          ),
      ],
      columns: const ['Code', 'Route', 'Vehicle', 'Driver', 'Status', 'Dist.'],
      rows: [
        for (final t in trips)
          [
            t.tripCode,
            '${t.origin} -> ${t.destination}',
            t.vehiclePlate,
            t.driverName,
            t.status.label,
            t.distanceKm != null
                ? '${AppFormatters.number(t.distanceKm!)} km'
                : '-',
          ],
      ],
      recordCount: trips.length,
      numericTotal: totalDistance.toDouble(),
    );
  }

  Future<OperationalReport> _buildDriversReport(
    Database db,
    ReportFilter filter,
    String generatedAt,
    String filterSummary,
  ) async {
    final where = <String>['d.deleted_at IS NULL'];
    final args = <Object?>[];
    if (filter.driverId != null) {
      where.add('d.id = ?');
      args.add(filter.driverId);
    }

    final rows = await db.rawQuery('''
      SELECT
        d.*,
        u.email AS linked_user_email,
        (
          SELECT COUNT(*)
          FROM trips t
          WHERE t.driver_id = d.id AND t.deleted_at IS NULL
        ) AS trip_count
      FROM drivers d
      LEFT JOIN users u ON u.id = d.user_id
      WHERE ${where.join(' AND ')}
      ORDER BY d.full_name ASC
    ''', args);

    final statusCounts = <DriverStatus, int>{
      for (final s in DriverStatus.values) s: 0,
    };
    final tableRows = <List<String>>[];
    var totalAssignedTrips = 0;

    for (final row in rows) {
      final driver = Driver.fromMap(row);
      final tripCount = (row['trip_count'] as num?)?.toInt() ?? 0;
      statusCounts[driver.status] = (statusCounts[driver.status] ?? 0) + 1;
      totalAssignedTrips += tripCount;
      tableRows.add([
        driver.fullName,
        driver.phone,
        '${driver.licenseType} (${driver.licenseNumber})',
        AppFormatters.shortDate(driver.licenseExpiry),
        driver.status.label,
        '$tripCount',
      ]);
    }

    return OperationalReport(
      type: ReportType.drivers,
      title: ReportType.drivers.label,
      generatedAt: generatedAt,
      filterSummary: filterSummary,
      summaryMetrics: [
        ReportMetric(label: 'Total Drivers', value: '${rows.length}'),
        ReportMetric(
          label: 'Available',
          value: '${statusCounts[DriverStatus.available] ?? 0}',
        ),
        ReportMetric(
          label: 'On Trip',
          value: '${statusCounts[DriverStatus.onTrip] ?? 0}',
        ),
        ReportMetric(label: 'Recorded Trips', value: '$totalAssignedTrips'),
      ],
      chartTitle: 'Drivers by Status',
      chartSeries: [
        for (final s in DriverStatus.values)
          ReportChartPoint(
            label: s.label,
            value: (statusCounts[s] ?? 0).toDouble(),
          ),
      ],
      columns: const ['Name', 'Phone', 'SIM', 'SIM Expiry', 'Status', 'Trips'],
      rows: tableRows,
      recordCount: rows.length,
      numericTotal: totalAssignedTrips.toDouble(),
    );
  }

  Future<OperationalReport> _buildMaintenanceReport(
    Database db,
    ReportFilter filter,
    String generatedAt,
    String filterSummary,
  ) async {
    final where = <String>['m.deleted_at IS NULL'];
    final args = <Object?>[];
    _applyDateRange(
      where,
      args,
      'm.service_date',
      filter.startDate,
      filter.endDate,
    );
    if (filter.vehicleId != null) {
      where.add('m.vehicle_id = ?');
      args.add(filter.vehicleId);
    }

    final rows = await db.rawQuery('''
      SELECT
        m.*,
        v.plate_number AS vehicle_plate,
        v.brand AS vehicle_brand,
        v.model AS vehicle_model,
        v.deleted_at AS vehicle_deleted_at
      FROM maintenance_records m
      INNER JOIN vehicles v ON v.id = m.vehicle_id
      WHERE ${where.join(' AND ')}
      ORDER BY m.service_date DESC, m.id DESC
    ''', args);

    final records = rows.map(MaintenanceRecord.fromMap).toList();
    var totalCost = 0.0;
    final costByVehicle = <String, double>{};
    var activeJobs = 0;

    for (final r in records) {
      if (r.status != MaintenanceStatus.cancelled) {
        totalCost += r.cost;
        costByVehicle[r.vehiclePlate] =
            (costByVehicle[r.vehiclePlate] ?? 0) + r.cost;
      }
      if (r.status == MaintenanceStatus.scheduled ||
          r.status == MaintenanceStatus.inProgress) {
        activeJobs++;
      }
    }

    return OperationalReport(
      type: ReportType.maintenance,
      title: ReportType.maintenance.label,
      generatedAt: generatedAt,
      filterSummary: filterSummary,
      summaryMetrics: [
        ReportMetric(label: 'Records', value: '${records.length}'),
        ReportMetric(label: 'Active / Sched.', value: '$activeJobs'),
        ReportMetric(
          label: 'Total Cost',
          value: AppFormatters.currency(totalCost),
        ),
      ],
      chartTitle: 'Maintenance Cost by Vehicle',
      chartSeries: [
        for (final entry in costByVehicle.entries)
          ReportChartPoint(label: entry.key, value: entry.value),
      ],
      columns: const [
        'Date',
        'Vehicle',
        'Service',
        'Workshop',
        'Status',
        'Cost',
      ],
      rows: [
        for (final r in records)
          [
            AppFormatters.shortDate(r.serviceDate),
            r.vehiclePlate,
            r.serviceType,
            r.workshop ?? '-',
            r.status.label,
            AppFormatters.currency(r.cost),
          ],
      ],
      recordCount: records.length,
      numericTotal: totalCost,
    );
  }

  Future<OperationalReport> _buildFuelReport(
    Database db,
    ReportFilter filter,
    String generatedAt,
    String filterSummary,
  ) async {
    final where = <String>['f.deleted_at IS NULL'];
    final args = <Object?>[];
    _applyDateRange(
      where,
      args,
      'f.filled_at',
      filter.startDate,
      filter.endDate,
    );
    if (filter.vehicleId != null) {
      where.add('f.vehicle_id = ?');
      args.add(filter.vehicleId);
    }

    final rows = await db.rawQuery('''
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
      WHERE ${where.join(' AND ')}
      ORDER BY f.filled_at DESC, f.id DESC
    ''', args);

    final totalLiters = rows.fold<double>(
      0,
      (sum, r) => sum + ((r['liters'] as num?)?.toDouble() ?? 0),
    );
    final totalCost = rows.fold<double>(
      0,
      (sum, r) => sum + ((r['total_cost'] as num?)?.toDouble() ?? 0),
    );
    final costByVehicle = <String, double>{};
    final tableRows = <List<String>>[];

    for (final row in rows) {
      final plate = (row['vehicle_plate'] as String?) ?? '-';
      final fuelType = (row['fuel_type'] as String?) ?? 'Diesel';
      final liters = (row['liters'] as num?)?.toDouble() ?? 0;
      final price = (row['price_per_liter'] as num?)?.toDouble() ?? 0;
      final cost = (row['total_cost'] as num?)?.toDouble() ?? 0;
      final odo = (row['odometer_km'] as num?)?.toInt() ?? 0;
      final filledAt = (row['filled_at'] as String?) ?? '';

      costByVehicle[plate] = (costByVehicle[plate] ?? 0) + cost;
      tableRows.add([
        AppFormatters.shortDate(filledAt),
        plate,
        fuelType,
        '${AppFormatters.number(liters)} L',
        AppFormatters.currency(price),
        '${AppFormatters.number(odo)} km',
        AppFormatters.currency(cost),
      ]);
    }

    final avgPrice = totalLiters > 0 ? totalCost / totalLiters : 0;

    return OperationalReport(
      type: ReportType.fuel,
      title: ReportType.fuel.label,
      generatedAt: generatedAt,
      filterSummary: filterSummary,
      summaryMetrics: [
        ReportMetric(label: 'Refills', value: '${rows.length}'),
        ReportMetric(
          label: 'Total Liters',
          value: '${AppFormatters.number(totalLiters)} L',
        ),
        ReportMetric(
          label: 'Avg Price / L',
          value: AppFormatters.currency(avgPrice),
        ),
        ReportMetric(
          label: 'Total Cost',
          value: AppFormatters.currency(totalCost),
        ),
      ],
      chartTitle: 'Fuel Cost by Vehicle',
      chartSeries: [
        for (final entry in costByVehicle.entries)
          ReportChartPoint(label: entry.key, value: entry.value),
      ],
      columns: const [
        'Date',
        'Vehicle',
        'Type',
        'Liters',
        'Price/L',
        'Odometer',
        'Total',
      ],
      rows: tableRows,
      recordCount: rows.length,
      numericTotal: totalCost,
    );
  }

  Future<OperationalReport> _buildExpensesReport(
    Database db,
    ReportFilter filter,
    String generatedAt,
    String filterSummary,
  ) async {
    final where = <String>['e.deleted_at IS NULL'];
    final args = <Object?>[];
    _applyDateRange(
      where,
      args,
      'e.expense_date',
      filter.startDate,
      filter.endDate,
    );
    if (filter.vehicleId != null) {
      where.add('e.vehicle_id = ?');
      args.add(filter.vehicleId);
    }

    final rows = await db.rawQuery('''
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
      WHERE ${where.join(' AND ')}
      ORDER BY e.expense_date DESC, e.id DESC
    ''', args);

    final expenses = rows.map(Expense.fromMap).toList();
    var totalAmount = 0.0;
    final byCategory = <ExpenseCategory, double>{};

    for (final e in expenses) {
      totalAmount += e.amount;
      byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
    }

    return OperationalReport(
      type: ReportType.expenses,
      title: ReportType.expenses.label,
      generatedAt: generatedAt,
      filterSummary: filterSummary,
      summaryMetrics: [
        ReportMetric(label: 'Entries', value: '${expenses.length}'),
        ReportMetric(label: 'Categories', value: '${byCategory.length}'),
        ReportMetric(
          label: 'Total Expense',
          value: AppFormatters.currency(totalAmount),
        ),
      ],
      chartTitle: 'Expenses by Category',
      chartSeries: [
        for (final entry in byCategory.entries)
          ReportChartPoint(label: entry.key.label, value: entry.value),
      ],
      columns: const [
        'Date',
        'Category',
        'Vehicle',
        'Trip',
        'Description',
        'Amount',
      ],
      rows: [
        for (final e in expenses)
          [
            AppFormatters.shortDate(e.expenseDate),
            e.category.label,
            e.vehiclePlate ?? '-',
            e.tripCode ?? '-',
            e.description ?? '-',
            AppFormatters.currency(e.amount),
          ],
      ],
      recordCount: expenses.length,
      numericTotal: totalAmount,
    );
  }

  void _applyDateRange(
    List<String> where,
    List<Object?> args,
    String column,
    String startDate,
    String endDate,
  ) {
    final start = startDate.trim();
    final end = endDate.trim();
    if (start.isNotEmpty) {
      where.add('substr($column, 1, 10) >= ?');
      args.add(start);
    }
    if (end.isNotEmpty) {
      where.add('substr($column, 1, 10) <= ?');
      args.add(end);
    }
  }

  String _describeFilter(ReportFilter filter) {
    final parts = <String>[];
    if (filter.type.supportsDateFilter &&
        (filter.startDate.isNotEmpty || filter.endDate.isNotEmpty)) {
      final start = filter.startDate.isEmpty ? '...' : filter.startDate;
      final end = filter.endDate.isEmpty ? '...' : filter.endDate;
      parts.add('Period: $start to $end');
    }
    if (filter.type.supportsVehicleFilter && filter.vehicleId != null) {
      parts.add('Vehicle ID: #${filter.vehicleId}');
    }
    if (filter.type.supportsDriverFilter && filter.driverId != null) {
      parts.add('Driver ID: #${filter.driverId}');
    }
    return parts.isEmpty ? 'All local SQLite records' : parts.join(' | ');
  }
}
