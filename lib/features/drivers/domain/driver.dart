enum DriverStatus {
  available('available', 'Available'),
  onTrip('on_trip', 'On Trip'),
  offDuty('off_duty', 'Off Duty'),
  inactive('inactive', 'Inactive');

  const DriverStatus(this.value, this.label);

  final String value;
  final String label;

  static DriverStatus fromValue(String value) {
    return DriverStatus.values.firstWhere(
      (s) => s.value == value.toLowerCase(),
      orElse: () => DriverStatus.available,
    );
  }
}

class Driver {
  const Driver({
    required this.id,
    this.userId,
    this.linkedUserEmail,
    required this.fullName,
    required this.phone,
    required this.address,
    required this.licenseNumber,
    required this.licenseType,
    required this.licenseExpiry,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final int id;
  final int? userId;
  final String? linkedUserEmail;
  final String fullName;
  final String phone;
  final String address;
  final String licenseNumber;
  final String licenseType;
  final String licenseExpiry;
  final DriverStatus status;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  bool get isArchived => deletedAt != null;

  DateTime? get licenseExpiryDate => DateTime.tryParse(licenseExpiry);

  bool get isLicenseExpired {
    final expiry = licenseExpiryDate;
    if (expiry == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return expiry.isBefore(today);
  }

  bool get isLicenseExpiringSoon {
    final expiry = licenseExpiryDate;
    if (expiry == null || isLicenseExpired) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return expiry.difference(today).inDays <= 30;
  }

  factory Driver.fromMap(Map<String, Object?> map) {
    return Driver(
      id: map['id']! as int,
      userId: map['user_id'] as int?,
      linkedUserEmail: map['linked_user_email'] as String?,
      fullName: map['full_name']! as String,
      phone: map['phone']! as String,
      address: (map['address'] as String?) ?? '',
      licenseNumber: map['license_number']! as String,
      licenseType: (map['license_type'] as String?) ?? 'SIM B1',
      licenseExpiry: map['license_expiry']! as String,
      status: DriverStatus.fromValue(map['status']! as String),
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at']! as String,
      deletedAt: map['deleted_at'] as String?,
    );
  }
}

class DriverUserOption {
  const DriverUserOption({
    required this.id,
    required this.fullName,
    required this.email,
  });

  final int id;
  final String fullName;
  final String email;
}

class DriverInput {
  const DriverInput({
    this.userId,
    required this.fullName,
    required this.phone,
    required this.address,
    required this.licenseNumber,
    required this.licenseType,
    required this.licenseExpiry,
    required this.status,
  });

  final int? userId;
  final String fullName;
  final String phone;
  final String address;
  final String licenseNumber;
  final String licenseType;
  final String licenseExpiry;
  final DriverStatus status;
}

class DriverException implements Exception {
  const DriverException(this.message);
  final String message;

  @override
  String toString() => message;
}
