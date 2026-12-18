enum MaintenanceStatus {
  scheduled('scheduled', 'Scheduled'),
  inProgress('in_progress', 'In Progress'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const MaintenanceStatus(this.value, this.label);

  final String value;
  final String label;

  static MaintenanceStatus fromValue(String value) {
    return MaintenanceStatus.values.firstWhere(
      (s) => s.value == value.toLowerCase(),
      orElse: () => MaintenanceStatus.scheduled,
    );
  }
}

class MaintenanceRecord {
  const MaintenanceRecord({
    required this.id,
    required this.vehicleId,
    required this.vehiclePlate,
    required this.vehicleDisplayName,
    required this.vehicleIsArchived,
    required this.serviceType,
    this.description,
    required this.serviceDate,
    required this.odometerKm,
    this.workshop,
    this.nextServiceDate,
    required this.cost,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final int id;
  final int vehicleId;
  final String vehiclePlate;
  final String vehicleDisplayName;
  final bool vehicleIsArchived;
  final String serviceType;
  final String? description;
  final String serviceDate;
  final int odometerKm;
  final String? workshop;
  final String? nextServiceDate;
  final double cost;
  final MaintenanceStatus status;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  bool get canEdit => status != MaintenanceStatus.cancelled;

  factory MaintenanceRecord.fromMap(Map<String, Object?> map) {
    final brand = (map['vehicle_brand'] as String?) ?? '';
    final model = (map['vehicle_model'] as String?) ?? '';
    return MaintenanceRecord(
      id: map['id']! as int,
      vehicleId: map['vehicle_id']! as int,
      vehiclePlate: (map['vehicle_plate'] as String?) ?? '-',
      vehicleDisplayName: '$brand $model'.trim(),
      vehicleIsArchived: map['vehicle_deleted_at'] != null,
      serviceType: map['service_type']! as String,
      description: map['description'] as String?,
      serviceDate: map['service_date']! as String,
      odometerKm: (map['odometer_km'] as num?)?.toInt() ?? 0,
      workshop: map['workshop'] as String?,
      nextServiceDate: map['next_service_date'] as String?,
      cost: (map['cost'] as num?)?.toDouble() ?? 0,
      status: MaintenanceStatus.fromValue(map['status']! as String),
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at']! as String,
      deletedAt: map['deleted_at'] as String?,
    );
  }
}

class MaintenanceInput {
  const MaintenanceInput({
    required this.vehicleId,
    required this.serviceType,
    this.description,
    required this.serviceDate,
    required this.odometerKm,
    this.workshop,
    this.nextServiceDate,
    required this.cost,
    required this.status,
  });

  final int vehicleId;
  final String serviceType;
  final String? description;
  final String serviceDate;
  final int odometerKm;
  final String? workshop;
  final String? nextServiceDate;
  final double cost;
  final MaintenanceStatus status;
}

class MaintenanceSummary {
  const MaintenanceSummary({
    required this.recordCount,
    required this.totalCost,
    required this.scheduledCount,
    required this.inProgressCount,
    required this.completedCount,
  });

  final int recordCount;
  final double totalCost;
  final int scheduledCount;
  final int inProgressCount;
  final int completedCount;
}

class MaintenanceException implements Exception {
  const MaintenanceException(this.message);
  final String message;

  @override
  String toString() => message;
}
