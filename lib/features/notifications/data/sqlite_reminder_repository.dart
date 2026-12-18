import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';
import '../domain/fleet_reminder.dart';
import '../domain/reminder_repository.dart';

class SqliteReminderRepository implements ReminderRepository {
  SqliteReminderRepository({required this.appDatabase});

  final AppDatabase appDatabase;

  @override
  Future<List<FleetReminder>> fetchUpcomingReminders({
    DateTime? now,
    int windowDays = 30,
    int? restrictToDriverUserId,
    bool includeFleetAdminReminders = true,
  }) async {
    final db = await appDatabase.database;
    final refNow = now ?? DateTime.now();
    final refDay = DateTime(refNow.year, refNow.month, refNow.day);
    final cutoffDay = refDay.add(Duration(days: windowDays));
    final reminders = <FleetReminder>[];

    if (includeFleetAdminReminders) {
      // 1. Scheduled maintenance & next service reminders
      final maintRows = await db.rawQuery('''
        SELECT
          m.id,
          m.service_type,
          m.service_date,
          m.next_service_date,
          m.status,
          v.plate_number
        FROM maintenance_records m
        INNER JOIN vehicles v ON v.id = m.vehicle_id
        WHERE m.deleted_at IS NULL
          AND v.deleted_at IS NULL
          AND m.status != 'cancelled'
          AND (
            m.status IN ('scheduled', 'in_progress')
            OR m.next_service_date IS NOT NULL
          )
      ''');

      for (final row in maintRows) {
        final id = row['id']! as int;
        final plate = row['plate_number']! as String;
        final serviceType = row['service_type']! as String;
        final status = row['status']! as String;
        final nextDateStr = row['next_service_date'] as String?;
        final targetDateStr = status == 'completed'
            ? nextDateStr
            : (row['service_date']! as String);
        if (targetDateStr == null || targetDateStr.isEmpty) continue;

        final parsed = DateTime.tryParse(targetDateStr);
        if (parsed == null) continue;
        final dueDay = DateTime(parsed.year, parsed.month, parsed.day);
        if (dueDay.isAfter(cutoffDay)) continue;

        final daysRemaining = dueDay.difference(refDay).inDays;
        reminders.add(
          FleetReminder(
            id: 100000 + id,
            type: ReminderType.maintenanceDue,
            title: 'Service Due: $plate',
            body: '$serviceType (${AppFormatters.shortDate(targetDateStr)})',
            dueAt: DateTime(dueDay.year, dueDay.month, dueDay.day, 8),
            daysRemaining: daysRemaining,
            routePath: '/maintenance/$id',
          ),
        );
      }

      // 2. Vehicle tax expiry reminders (when tax_expiry_date is provided)
      final vehicleRows = await db.query(
        'vehicles',
        columns: ['id', 'plate_number', 'brand', 'model', 'tax_expiry_date'],
        where: "deleted_at IS NULL AND status != 'inactive' AND tax_expiry_date IS NOT NULL",
      );
      for (final row in vehicleRows) {
        final taxStr = row['tax_expiry_date'] as String?;
        if (taxStr == null || taxStr.isEmpty) continue;
        final parsed = DateTime.tryParse(taxStr);
        if (parsed == null) continue;
        final dueDay = DateTime(parsed.year, parsed.month, parsed.day);
        if (dueDay.isAfter(cutoffDay)) continue;

        final id = row['id']! as int;
        final plate = row['plate_number']! as String;
        final daysRemaining = dueDay.difference(refDay).inDays;
        reminders.add(
          FleetReminder(
            id: 200000 + id,
            type: ReminderType.vehicleTaxDue,
            title: 'Vehicle Tax Due: $plate',
            body:
                '${row['brand']} ${row['model']} tax expires ${AppFormatters.shortDate(taxStr)}',
            dueAt: DateTime(dueDay.year, dueDay.month, dueDay.day, 8),
            daysRemaining: daysRemaining,
            routePath: '/vehicles/$id',
          ),
        );
      }
    }

    // 3. Driver SIM expiry reminders
    final driverWhere = <String>['deleted_at IS NULL', "status != 'inactive'"];
    final driverArgs = <Object?>[];
    if (!includeFleetAdminReminders && restrictToDriverUserId != null) {
      driverWhere.add('user_id = ?');
      driverArgs.add(restrictToDriverUserId);
    }
    if (includeFleetAdminReminders || restrictToDriverUserId != null) {
      final driverRows = await db.query(
        'drivers',
        columns: ['id', 'full_name', 'license_type', 'license_expiry'],
        where: driverWhere.join(' AND '),
        whereArgs: driverArgs,
      );
      for (final row in driverRows) {
        final expiryStr = row['license_expiry']! as String;
        final parsed = DateTime.tryParse(expiryStr);
        if (parsed == null) continue;
        final dueDay = DateTime(parsed.year, parsed.month, parsed.day);
        if (dueDay.isAfter(cutoffDay)) continue;

        final id = row['id']! as int;
        final name = row['full_name']! as String;
        final licenseType = row['license_type']! as String;
        final daysRemaining = dueDay.difference(refDay).inDays;
        reminders.add(
          FleetReminder(
            id: 300000 + id,
            type: ReminderType.driverLicenseDue,
            title: 'SIM Expiry: $name',
            body: '$licenseType expires ${AppFormatters.shortDate(expiryStr)}',
            dueAt: DateTime(dueDay.year, dueDay.month, dueDay.day, 8),
            daysRemaining: daysRemaining,
            routePath: includeFleetAdminReminders ? '/drivers/$id' : '/profile',
          ),
        );
      }
    }

    // 4. Scheduled trip reminders (within next 7 days or due today/overdue)
    final tripCutoff = refDay.add(const Duration(days: 7));
    final tripWhere = <String>[
      't.deleted_at IS NULL',
      "t.status = 'scheduled'",
    ];
    final tripArgs = <Object?>[];
    if (restrictToDriverUserId != null) {
      tripWhere.add('d.user_id = ?');
      tripArgs.add(restrictToDriverUserId);
    }
    final tripRows = await db.rawQuery('''
      SELECT
        t.id,
        t.trip_code,
        t.origin,
        t.destination,
        t.scheduled_at,
        v.plate_number
      FROM trips t
      INNER JOIN vehicles v ON v.id = t.vehicle_id
      INNER JOIN drivers d ON d.id = t.driver_id
      WHERE ${tripWhere.join(' AND ')}
    ''', tripArgs);

    for (final row in tripRows) {
      final scheduledStr = row['scheduled_at']! as String;
      final parsed = DateTime.tryParse(scheduledStr);
      if (parsed == null) continue;
      final dueDay = DateTime(parsed.year, parsed.month, parsed.day);
      if (dueDay.isAfter(tripCutoff)) continue;

      final id = row['id']! as int;
      final tripCode = row['trip_code']! as String;
      final plate = row['plate_number']! as String;
      final daysRemaining = dueDay.difference(refDay).inDays;
      reminders.add(
        FleetReminder(
          id: 400000 + id,
          type: ReminderType.scheduledTrip,
          title: 'Scheduled Trip: $tripCode',
          body:
              '$plate • ${row['origin']} → ${row['destination']} (${AppFormatters.shortDateTime(scheduledStr)})',
          dueAt: parsed,
          daysRemaining: daysRemaining,
          routePath: '/trips/$id',
        ),
      );
    }

    reminders.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return reminders;
  }
}
