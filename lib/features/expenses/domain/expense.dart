enum ExpenseCategory {
  fuel('fuel', 'Fuel'),
  maintenance('maintenance', 'Maintenance'),
  toll('toll', 'Toll'),
  parking('parking', 'Parking'),
  tripOperations('trip_operations', 'Trip Operations'),
  other('other', 'Other');

  const ExpenseCategory(this.value, this.label);

  final String value;
  final String label;

  static ExpenseCategory fromValue(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'toll & parking') return ExpenseCategory.toll;
    return ExpenseCategory.values.firstWhere(
      (c) => c.value == normalized || c.label.toLowerCase() == normalized,
      orElse: () => ExpenseCategory.other,
    );
  }
}

class Expense {
  const Expense({
    required this.id,
    this.vehicleId,
    this.tripId,
    this.vehiclePlate,
    this.vehicleDisplayName,
    required this.vehicleIsArchived,
    this.tripCode,
    required this.category,
    required this.amount,
    required this.expenseDate,
    this.description,
    this.receiptRef,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final int id;
  final int? vehicleId;
  final int? tripId;
  final String? vehiclePlate;
  final String? vehicleDisplayName;
  final bool vehicleIsArchived;
  final String? tripCode;
  final ExpenseCategory category;
  final double amount;
  final String expenseDate;
  final String? description;
  final String? receiptRef;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  factory Expense.fromMap(Map<String, Object?> map) {
    final brand = (map['vehicle_brand'] as String?) ?? '';
    final model = (map['vehicle_model'] as String?) ?? '';
    final display = '$brand $model'.trim();
    return Expense(
      id: map['id']! as int,
      vehicleId: map['vehicle_id'] as int?,
      tripId: map['trip_id'] as int?,
      vehiclePlate: map['vehicle_plate'] as String?,
      vehicleDisplayName: display.isEmpty ? null : display,
      vehicleIsArchived: map['vehicle_deleted_at'] != null,
      tripCode: map['trip_code'] as String?,
      category: ExpenseCategory.fromValue(map['category']! as String),
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      expenseDate: map['expense_date']! as String,
      description: map['description'] as String?,
      receiptRef: map['receipt_ref'] as String?,
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at']! as String,
      deletedAt: map['deleted_at'] as String?,
    );
  }
}

class ExpenseInput {
  const ExpenseInput({
    this.vehicleId,
    this.tripId,
    required this.category,
    required this.amount,
    required this.expenseDate,
    this.description,
    this.receiptRef,
  });

  final int? vehicleId;
  final int? tripId;
  final ExpenseCategory category;
  final double amount;
  final String expenseDate;
  final String? description;
  final String? receiptRef;
}

class ExpenseSummary {
  const ExpenseSummary({
    required this.expenseCount,
    required this.totalAmount,
    required this.totalsByCategory,
  });

  final int expenseCount;
  final double totalAmount;
  final Map<ExpenseCategory, double> totalsByCategory;
}

class ExpenseException implements Exception {
  const ExpenseException(this.message);
  final String message;

  @override
  String toString() => message;
}
