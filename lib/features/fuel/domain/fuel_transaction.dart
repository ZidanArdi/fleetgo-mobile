class FuelTransaction {
  const FuelTransaction({
    required this.id,
    required this.vehicleId,
    this.tripId,
    required this.vehiclePlate,
    required this.vehicleDisplayName,
    required this.vehicleIsArchived,
    this.tripCode,
    required this.fuelType,
    required this.liters,
    required this.pricePerLiter,
    required this.totalCost,
    required this.odometerKm,
    required this.filledAt,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  static const List<String> fuelTypes = [
    'Bio Solar',
    'Dexlite',
    'Pertamina Dex',
    'Pertalite',
    'Pertamax',
    'Diesel',
    'Gasoline',
  ];

  final int id;
  final int vehicleId;
  final int? tripId;
  final String vehiclePlate;
  final String vehicleDisplayName;
  final bool vehicleIsArchived;
  final String? tripCode;
  final String fuelType;
  final double liters;
  final double pricePerLiter;
  final double totalCost;
  final int odometerKm;
  final String filledAt;
  final String? notes;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  factory FuelTransaction.fromMap(Map<String, Object?> map) {
    final brand = (map['vehicle_brand'] as String?) ?? '';
    final model = (map['vehicle_model'] as String?) ?? '';
    final liters = (map['liters'] as num?)?.toDouble() ?? 0;
    final totalCost = (map['total_cost'] as num?)?.toDouble() ?? 0;
    final storedPrice = (map['price_per_liter'] as num?)?.toDouble() ?? 0;
    final pricePerLiter = storedPrice > 0
        ? storedPrice
        : (liters > 0 ? totalCost / liters : 0.0);

    return FuelTransaction(
      id: map['id']! as int,
      vehicleId: map['vehicle_id']! as int,
      tripId: map['trip_id'] as int?,
      vehiclePlate: (map['vehicle_plate'] as String?) ?? '-',
      vehicleDisplayName: '$brand $model'.trim(),
      vehicleIsArchived: map['vehicle_deleted_at'] != null,
      tripCode: map['trip_code'] as String?,
      fuelType: (map['fuel_type'] as String?) ?? 'Diesel',
      liters: liters,
      pricePerLiter: pricePerLiter,
      totalCost: totalCost,
      odometerKm: (map['odometer_km'] as num?)?.toInt() ?? 0,
      filledAt: map['filled_at']! as String,
      notes: map['notes'] as String?,
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at']! as String,
      deletedAt: map['deleted_at'] as String?,
    );
  }
}

class FuelTransactionInput {
  const FuelTransactionInput({
    required this.vehicleId,
    this.tripId,
    required this.fuelType,
    required this.liters,
    required this.pricePerLiter,
    required this.odometerKm,
    required this.filledAt,
    this.notes,
  });

  final int vehicleId;
  final int? tripId;
  final String fuelType;
  final double liters;
  final double pricePerLiter;
  final int odometerKm;
  final String filledAt;
  final String? notes;

  double get computedTotalCost => liters * pricePerLiter;
}

class FuelSummary {
  const FuelSummary({
    required this.transactionCount,
    required this.totalLiters,
    required this.totalCost,
  });

  final int transactionCount;
  final double totalLiters;
  final double totalCost;

  double get averagePricePerLiter =>
      totalLiters > 0 ? totalCost / totalLiters : 0;
}

class FuelException implements Exception {
  const FuelException(this.message);
  final String message;

  @override
  String toString() => message;
}
