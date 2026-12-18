import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/driver.dart';
import '../domain/driver_repository.dart';

class SqliteDriverRepository implements DriverRepository {
  SqliteDriverRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  static final RegExp _licensePattern = RegExp(r'^[A-Z0-9-]{5,25}$');
  static final RegExp _phonePattern = RegExp(r'^[0-9+\-\s]{8,18}$');

  @override
  Future<List<Driver>> fetchDrivers({
    String? search,
    DriverStatus? status,
    bool includeArchived = false,
  }) async {
    final db = await appDatabase.database;
    final where = <String>[];
    final args = <Object?>[];

    if (!includeArchived) {
      where.add('d.deleted_at IS NULL');
    }
    if (status != null) {
      where.add('d.status = ?');
      args.add(status.value);
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      final pattern = '%${query.toLowerCase()}%';
      where.add(
        '(LOWER(d.full_name) LIKE ? OR LOWER(d.phone) LIKE ? OR LOWER(d.license_number) LIKE ? OR LOWER(d.license_type) LIKE ?)',
      );
      args.addAll([pattern, pattern, pattern, pattern]);
    }

    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.rawQuery('''
      SELECT d.*, u.email AS linked_user_email
      FROM drivers d
      LEFT JOIN users u ON u.id = d.user_id
      $whereClause
      ORDER BY d.deleted_at IS NOT NULL ASC, d.updated_at DESC, d.id DESC
    ''', args);

    return rows.map(Driver.fromMap).toList();
  }

  @override
  Future<Driver?> getDriverById(int id) async {
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT d.*, u.email AS linked_user_email
      FROM drivers d
      LEFT JOIN users u ON u.id = d.user_id
      WHERE d.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return Driver.fromMap(rows.first);
  }

  @override
  Future<List<DriverUserOption>> fetchLinkableDriverUsers({
    int? currentDriverUserId,
  }) async {
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT id, full_name, email
      FROM users
      WHERE role = 'driver'
        AND is_active = 1
        AND deleted_at IS NULL
        AND (
          id NOT IN (SELECT user_id FROM drivers WHERE user_id IS NOT NULL)
          OR id = ?
        )
      ORDER BY full_name ASC
      ''',
      [currentDriverUserId ?? -1],
    );
    return rows
        .map(
          (r) => DriverUserOption(
            id: r['id']! as int,
            fullName: r['full_name']! as String,
            email: r['email']! as String,
          ),
        )
        .toList();
  }

  @override
  Future<Driver> createDriver(DriverInput input) async {
    final normalizedLicense = _validateAndNormalize(input);
    final db = await appDatabase.database;

    await _ensureUniqueLicense(db, normalizedLicense);
    if (input.userId != null) {
      await _ensureUniqueUserLink(db, input.userId!);
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final id = await db.insert('drivers', {
      'user_id': input.userId,
      'full_name': input.fullName.trim(),
      'phone': input.phone.trim(),
      'address': input.address.trim(),
      'license_number': normalizedLicense,
      'license_type': input.licenseType.trim(),
      'license_expiry': input.licenseExpiry.trim(),
      'status': input.status.value,
      'created_at': now,
      'updated_at': now,
    });

    return (await getDriverById(id))!;
  }

  @override
  Future<Driver> updateDriver(int id, DriverInput input) async {
    final normalizedLicense = _validateAndNormalize(input);
    final db = await appDatabase.database;

    final existing = await getDriverById(id);
    if (existing == null) {
      throw const DriverException('Driver not found.');
    }

    if (input.status != DriverStatus.onTrip) {
      final inProgressTrips = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM trips WHERE driver_id = ? AND status = 'in_progress' AND deleted_at IS NULL",
          [id],
        ),
      );
      if ((inProgressTrips ?? 0) > 0) {
        throw const DriverException(
          'Driver is currently on an in-progress trip and must remain On Trip.',
        );
      }
    }

    await _ensureUniqueLicense(db, normalizedLicense, excludeId: id);
    if (input.userId != null) {
      await _ensureUniqueUserLink(db, input.userId!, excludeId: id);
    }

    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'drivers',
      {
        'user_id': input.userId,
        'full_name': input.fullName.trim(),
        'phone': input.phone.trim(),
        'address': input.address.trim(),
        'license_number': normalizedLicense,
        'license_type': input.licenseType.trim(),
        'license_expiry': input.licenseExpiry.trim(),
        'status': input.status.value,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    return (await getDriverById(id))!;
  }

  @override
  Future<void> archiveDriver(int id) async {
    final db = await appDatabase.database;
    final existing = await getDriverById(id);
    if (existing == null) {
      throw const DriverException('Driver not found.');
    }

    final activeTrips = Sqflite.firstIntValue(
      await db.rawQuery(
        "SELECT COUNT(*) FROM trips WHERE driver_id = ? AND status IN ('scheduled', 'in_progress') AND deleted_at IS NULL",
        [id],
      ),
    );
    if ((activeTrips ?? 0) > 0) {
      throw const DriverException(
        'Cannot archive driver with scheduled or in-progress trips.',
      );
    }

    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'drivers',
      {
        'status': DriverStatus.inactive.value,
        'deleted_at': now,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> restoreDriver(int id) async {
    final db = await appDatabase.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'drivers',
      {
        'status': DriverStatus.available.value,
        'deleted_at': null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  String _validateAndNormalize(DriverInput input) {
    if (input.fullName.trim().isEmpty) {
      throw const DriverException('Driver name is required.');
    }
    final phone = input.phone.trim();
    if (!_phonePattern.hasMatch(phone)) {
      throw const DriverException('Enter a valid phone number.');
    }
    if (input.address.trim().isEmpty) {
      throw const DriverException('Address is required.');
    }
    final license = input.licenseNumber.trim().toUpperCase().replaceAll(
      RegExp(r'\s+'),
      '',
    );
    if (!_licensePattern.hasMatch(license)) {
      throw const DriverException(
        'Enter a valid license number (5-25 alphanumeric/dash characters).',
      );
    }
    if (input.licenseType.trim().isEmpty) {
      throw const DriverException('License type is required.');
    }
    final expiry = DateTime.tryParse(input.licenseExpiry.trim());
    if (expiry == null) {
      throw const DriverException(
        'Enter a valid license expiry date (YYYY-MM-DD).',
      );
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (input.status != DriverStatus.inactive && expiry.isBefore(today)) {
      throw const DriverException(
        'License expiry date cannot be in the past for an active driver.',
      );
    }
    return license;
  }

  Future<void> _ensureUniqueLicense(
    Database db,
    String normalizedLicense, {
    int? excludeId,
  }) async {
    final where = excludeId == null
        ? 'UPPER(license_number) = ?'
        : 'UPPER(license_number) = ? AND id != ?';
    final args = excludeId == null
        ? [normalizedLicense]
        : [normalizedLicense, excludeId];
    final rows = await db.query(
      'drivers',
      columns: ['id'],
      where: where,
      whereArgs: args,
      limit: 1,
    );
    if (rows.isNotEmpty) {
      throw DriverException(
        'License number "$normalizedLicense" is already registered.',
      );
    }
  }

  Future<void> _ensureUniqueUserLink(
    Database db,
    int userId, {
    int? excludeId,
  }) async {
    final where = excludeId == null ? 'user_id = ?' : 'user_id = ? AND id != ?';
    final args = excludeId == null ? [userId] : [userId, excludeId];
    final rows = await db.query(
      'drivers',
      columns: ['id'],
      where: where,
      whereArgs: args,
      limit: 1,
    );
    if (rows.isNotEmpty) {
      throw const DriverException(
        'Selected user account is already linked to another driver.',
      );
    }
  }
}
