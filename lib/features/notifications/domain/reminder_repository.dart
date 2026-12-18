import 'fleet_reminder.dart';

abstract interface class ReminderRepository {
  Future<List<FleetReminder>> fetchUpcomingReminders({
    DateTime? now,
    int windowDays = 30,
    int? restrictToDriverUserId,
    bool includeFleetAdminReminders = true,
  });
}
