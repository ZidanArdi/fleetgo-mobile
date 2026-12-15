class DashboardSummary {
  const DashboardSummary({
    required this.totalVehicles,
    required this.availableVehicles,
    required this.vehiclesInMaintenance,
    required this.activeTrips,
    required this.totalDrivers,
  });

  final int totalVehicles;
  final int availableVehicles;
  final int vehiclesInMaintenance;
  final int activeTrips;
  final int totalDrivers;
}
