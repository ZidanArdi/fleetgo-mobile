enum VehicleStatus {
  available('available', 'Available'),
  inUse('in_use', 'In Use'),
  maintenance('maintenance', 'Maintenance'),
  inactive('inactive', 'Inactive');

  const VehicleStatus(this.value, this.label);

  final String value;
  final String label;

  static VehicleStatus fromValue(String value) {
    final normalized = value.toLowerCase();
    if (normalized == 'retired') return VehicleStatus.inactive;
    return VehicleStatus.values.firstWhere(
      (s) => s.value == normalized,
      orElse: () => VehicleStatus.available,
    );
  }
}

class Vehicle {
  const Vehicle({
    required this.id,
    required this.plateNumber,
    required this.brand,
    required this.model,
    required this.year,
    required this.type,
    required this.capacity,
    required this.capacityUnit,
    required this.status,
    required this.odometerKm,
    this.taxExpiryDate,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final int id;
  final String plateNumber;
  final String brand;
  final String model;
  final int year;
  final String type;
  final double capacity;
  final String capacityUnit;
  final VehicleStatus status;
  final int odometerKm;
  final String? taxExpiryDate;
  final String? notes;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  bool get isArchived => deletedAt != null;

  String get displayName => '$brand $model ($year)';

  String get formattedCapacity {
    final value = capacity == capacity.roundToDouble()
        ? capacity.toInt().toString()
        : capacity.toStringAsFixed(1);
    return '$value $capacityUnit';
  }

  factory Vehicle.fromMap(Map<String, Object?> map) {
    return Vehicle(
      id: map['id']! as int,
      plateNumber: map['plate_number']! as String,
      brand: map['brand']! as String,
      model: map['model']! as String,
      year: map['year']! as int,
      type: map['type']! as String,
      capacity: (map['capacity'] as num?)?.toDouble() ?? 0,
      capacityUnit: (map['capacity_unit'] as String?) ?? 'kg',
      status: VehicleStatus.fromValue(map['status']! as String),
      odometerKm: (map['odometer_km'] as num?)?.toInt() ?? 0,
      taxExpiryDate: map['tax_expiry_date'] as String?,
      notes: map['notes'] as String?,
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at']! as String,
      deletedAt: map['deleted_at'] as String?,
    );
  }
}

class VehicleInput {
  const VehicleInput({
    required this.plateNumber,
    required this.brand,
    required this.model,
    required this.year,
    required this.type,
    required this.capacity,
    required this.capacityUnit,
    required this.status,
    required this.odometerKm,
    this.taxExpiryDate,
    this.notes,
  });

  final String plateNumber;
  final String brand;
  final String model;
  final int year;
  final String type;
  final double capacity;
  final String capacityUnit;
  final VehicleStatus status;
  final int odometerKm;
  final String? taxExpiryDate;
  final String? notes;
}

class VehicleException implements Exception {
  const VehicleException(this.message);
  final String message;

  @override
  String toString() => message;
}
