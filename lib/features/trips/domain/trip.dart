enum TripStatus {
  scheduled('scheduled', 'Scheduled'),
  inProgress('in_progress', 'In Progress'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const TripStatus(this.value, this.label);

  final String value;
  final String label;

  static TripStatus fromValue(String value) {
    return TripStatus.values.firstWhere(
      (s) => s.value == value.toLowerCase(),
      orElse: () => TripStatus.scheduled,
    );
  }
}

class Trip {
  const Trip({
    required this.id,
    required this.tripCode,
    required this.vehicleId,
    required this.driverId,
    required this.vehiclePlate,
    required this.vehicleDisplayName,
    required this.driverName,
    this.driverUserId,
    required this.origin,
    required this.destination,
    required this.scheduledAt,
    this.startedAt,
    this.completedAt,
    this.startOdometer,
    this.endOdometer,
    required this.status,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final int id;
  final String tripCode;
  final int vehicleId;
  final int driverId;
  final String vehiclePlate;
  final String vehicleDisplayName;
  final String driverName;
  final int? driverUserId;
  final String origin;
  final String destination;
  final String scheduledAt;
  final String? startedAt;
  final String? completedAt;
  final int? startOdometer;
  final int? endOdometer;
  final TripStatus status;
  final String? notes;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  bool get canStart => status == TripStatus.scheduled;
  bool get canComplete => status == TripStatus.inProgress;
  bool get canCancel =>
      status == TripStatus.scheduled || status == TripStatus.inProgress;
  bool get canEdit => status == TripStatus.scheduled;

  int? get distanceKm => (startOdometer != null && endOdometer != null)
      ? endOdometer! - startOdometer!
      : null;

  factory Trip.fromMap(Map<String, Object?> map) {
    final brand = (map['vehicle_brand'] as String?) ?? '';
    final model = (map['vehicle_model'] as String?) ?? '';
    return Trip(
      id: map['id']! as int,
      tripCode: map['trip_code']! as String,
      vehicleId: map['vehicle_id']! as int,
      driverId: map['driver_id']! as int,
      vehiclePlate: (map['vehicle_plate'] as String?) ?? '-',
      vehicleDisplayName: '$brand $model'.trim(),
      driverName: (map['driver_name'] as String?) ?? '-',
      driverUserId: map['driver_user_id'] as int?,
      origin: map['origin']! as String,
      destination: map['destination']! as String,
      scheduledAt: map['scheduled_at']! as String,
      startedAt: map['started_at'] as String?,
      completedAt: map['completed_at'] as String?,
      startOdometer: (map['start_odometer'] as num?)?.toInt(),
      endOdometer: (map['end_odometer'] as num?)?.toInt(),
      status: TripStatus.fromValue(map['status']! as String),
      notes: map['notes'] as String?,
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at']! as String,
      deletedAt: map['deleted_at'] as String?,
    );
  }
}

class TripInput {
  const TripInput({
    required this.vehicleId,
    required this.driverId,
    required this.origin,
    required this.destination,
    required this.scheduledAt,
    this.startOdometer,
    this.notes,
  });

  final int vehicleId;
  final int driverId;
  final String origin;
  final String destination;
  final String scheduledAt;
  final int? startOdometer;
  final String? notes;
}

class TripException implements Exception {
  const TripException(this.message);
  final String message;

  @override
  String toString() => message;
}
