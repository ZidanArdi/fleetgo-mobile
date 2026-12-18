import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/local_notification_service.dart';
import '../data/sqlite_reminder_repository.dart';
import '../domain/fleet_reminder.dart';
import '../domain/reminder_repository.dart';

final reminderRepositoryProvider = Provider<ReminderRepository>((ref) {
  return SqliteReminderRepository(appDatabase: ref.watch(appDatabaseProvider));
});

final localNotificationServiceProvider = Provider<LocalNotificationService>((
  ref,
) {
  return FlutterLocalNotificationService();
});

final upcomingRemindersProvider =
    FutureProvider.autoDispose<List<FleetReminder>>((ref) {
      final repo = ref.watch(reminderRepositoryProvider);
      final user = ref.watch(authControllerProvider).value;
      final isDriver = user?.role == UserRole.driver;
      return repo.fetchUpcomingReminders(
        restrictToDriverUserId: isDriver ? user?.id : null,
        includeFleetAdminReminders: !isDriver,
      );
    });
