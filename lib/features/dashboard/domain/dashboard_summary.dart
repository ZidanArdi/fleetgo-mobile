enum DashboardPeriod {
  all('all', 'All Time'),
  thisMonth('this_month', 'This Month'),
  last30Days('last_30_days', 'Last 30 Days'),
  last7Days('last_7_days', 'Last 7 Days');

  const DashboardPeriod(this.value, this.label);

  final String value;
  final String label;

  String? startDatePrefix([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final DateTime start;
    switch (this) {
      case DashboardPeriod.all:
        return null;
      case DashboardPeriod.thisMonth:
        start = DateTime(now.year, now.month, 1);
      case DashboardPeriod.last30Days:
        start = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 29));
      case DashboardPeriod.last7Days:
        start = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 6));
    }
    final y = start.year.toString().padLeft(4, '0');
    final m = start.month.toString().padLeft(2, '0');
    final d = start.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalVehicles,
    required this.availableVehicles,
    this.inUseVehicles = 0,
    required this.vehiclesInMaintenance,
    this.inactiveVehicles = 0,
    required this.activeTrips,
    this.scheduledTrips = 0,
    this.completedTrips = 0,
    this.cancelledTrips = 0,
    required this.totalDrivers,
    this.maintenanceCount = 0,
    this.activeMaintenanceCount = 0,
    this.totalMaintenanceCost = 0,
    this.fuelCost = 0,
    this.operationalExpenseCost = 0,
  });

  final int totalVehicles;
  final int availableVehicles;
  final int inUseVehicles;
  final int vehiclesInMaintenance;
  final int inactiveVehicles;
  final int activeTrips;
  final int scheduledTrips;
  final int completedTrips;
  final int cancelledTrips;
  final int totalDrivers;
  final int maintenanceCount;
  final int activeMaintenanceCount;
  final double totalMaintenanceCost;
  final double fuelCost;
  final double operationalExpenseCost;

  int get totalTrips =>
      scheduledTrips + activeTrips + completedTrips + cancelledTrips;

  double get totalCost =>
      totalMaintenanceCost + fuelCost + operationalExpenseCost;
}
