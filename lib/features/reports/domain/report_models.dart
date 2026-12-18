enum ReportType {
  vehicles('vehicles', 'Vehicles Report'),
  trips('trips', 'Trips Report'),
  drivers('drivers', 'Drivers Report'),
  maintenance('maintenance', 'Maintenance Report'),
  fuel('fuel', 'Fuel Report'),
  expenses('expenses', 'Expenses Report');

  const ReportType(this.value, this.label);

  final String value;
  final String label;

  bool get supportsDateFilter =>
      this != ReportType.vehicles && this != ReportType.drivers;

  bool get supportsVehicleFilter => this != ReportType.drivers;

  bool get supportsDriverFilter =>
      this == ReportType.trips || this == ReportType.drivers;
}

class ReportFilter {
  const ReportFilter({
    this.type = ReportType.trips,
    this.startDate = '',
    this.endDate = '',
    this.vehicleId,
    this.driverId,
  });

  final ReportType type;
  final String startDate;
  final String endDate;
  final int? vehicleId;
  final int? driverId;

  ReportFilter copyWith({
    ReportType? type,
    String? startDate,
    String? endDate,
    int? vehicleId,
    bool clearVehicle = false,
    int? driverId,
    bool clearDriver = false,
  }) {
    return ReportFilter(
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      vehicleId: clearVehicle ? null : (vehicleId ?? this.vehicleId),
      driverId: clearDriver ? null : (driverId ?? this.driverId),
    );
  }
}

class ReportMetric {
  const ReportMetric({required this.label, required this.value});

  final String label;
  final String value;
}

class ReportChartPoint {
  const ReportChartPoint({required this.label, required this.value});

  final String label;
  final double value;
}

class OperationalReport {
  const OperationalReport({
    required this.type,
    required this.title,
    required this.generatedAt,
    required this.filterSummary,
    required this.summaryMetrics,
    required this.chartTitle,
    required this.chartSeries,
    required this.columns,
    required this.rows,
    required this.recordCount,
    required this.numericTotal,
  });

  final ReportType type;
  final String title;
  final String generatedAt;
  final String filterSummary;
  final List<ReportMetric> summaryMetrics;
  final String chartTitle;
  final List<ReportChartPoint> chartSeries;
  final List<String> columns;
  final List<List<String>> rows;
  final int recordCount;
  final double numericTotal;
}
