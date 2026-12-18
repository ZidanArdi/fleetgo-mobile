import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/fleet_reminder.dart';
import 'notification_providers.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  ReminderType? _selectedType;
  bool _isSyncing = false;

  @override
  Widget build(BuildContext context) {
    final remindersAsync = ref.watch(upcomingRemindersProvider);
    final user = ref.watch(authControllerProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Local Reminders'),
        actions: [
          IconButton(
            tooltip: 'Refresh Reminders',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(upcomingRemindersProvider),
          ),
        ],
      ),
      body: remindersAsync.when(
        loading: () =>
            const AppLoadingView(message: 'Checking upcoming schedules...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(upcomingRemindersProvider),
        ),
        data: (reminders) {
          final filtered = _selectedType == null
              ? reminders
              : reminders.where((r) => r.type == _selectedType).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: AppColors.navy,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.notifications_active_outlined,
                            color: AppColors.emerald,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'On-Device Local Notifications',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Reminders are generated locally from SQLite records and scheduled directly on this device without server synchronization.',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 42),
                            ),
                            onPressed: _isSyncing
                                ? null
                                : () => _syncNotifications(reminders),
                            icon: const Icon(Icons.sync, size: 18),
                            label: Text(
                              _isSyncing
                                  ? 'Syncing...'
                                  : 'Grant & Sync (${reminders.length})',
                            ),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                              minimumSize: const Size(0, 42),
                            ),
                            onPressed: _sendTestNotification,
                            icon: const Icon(
                              Icons.notifications_outlined,
                              size: 18,
                            ),
                            label: const Text('Test Alert'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _selectedType == null,
                      onSelected: (_) => setState(() => _selectedType = null),
                    ),
                    const SizedBox(width: 8),
                    for (final type in ReminderType.values) ...[
                      FilterChip(
                        label: Text(type.label),
                        selected: _selectedType == type,
                        onSelected: (_) => setState(
                          () => _selectedType = _selectedType == type
                              ? null
                              : type,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const AppEmptyView(
                  icon: Icons.notifications_none,
                  title: 'No upcoming reminders',
                  subtitle: 'No service schedules, expiring documents, or scheduled trips fall within the reminder window.',
                )
              else
                for (final item in filtered) ...[
                  _ReminderCard(
                    reminder: item,
                    onTap: () {
                      final canOpen = _canNavigate(user?.role, item.type);
                      if (canOpen) {
                        context.push(item.routePath);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          );
        },
      ),
    );
  }

  bool _canNavigate(UserRole? role, ReminderType type) {
    if (role == null) return false;
    if (role == UserRole.admin) return true;
    if (role == UserRole.manager) {
      return type != ReminderType.maintenanceDue;
    }
    return type == ReminderType.scheduledTrip;
  }

  Future<void> _syncNotifications(List<FleetReminder> reminders) async {
    setState(() => _isSyncing = true);
    try {
      final service = ref.read(localNotificationServiceProvider);
      final granted = await service.requestPermissions();
      final scheduled = await service.syncReminders(reminders);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              granted
                  ? 'Synced $scheduled local reminders on this device.'
                  : 'Notification permission was not granted; $scheduled reminders queued locally.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _sendTestNotification() async {
    final service = ref.read(localNotificationServiceProvider);
    await service.requestPermissions();
    await service.showImmediateNotification(
      id: 999001,
      title: 'FleetGo Local Reminder',
      body: 'Offline local notifications are active on this device.',
      payload: '/reminders',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Triggered local test notification on device.'),
        ),
      );
    }
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.reminder, required this.onTap});

  final FleetReminder reminder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badgeColor, icon) = switch (reminder.type) {
      ReminderType.maintenanceDue => (AppColors.warning, Icons.build_outlined),
      ReminderType.vehicleTaxDue => (
        const Color(0xFF7E22CE),
        Icons.receipt_outlined,
      ),
      ReminderType.driverLicenseDue => (AppColors.danger, Icons.badge_outlined),
      ReminderType.scheduledTrip => (AppColors.emerald, Icons.route_outlined),
    };

    final dueLabel = reminder.daysRemaining < 0
        ? 'Overdue ${reminder.daysRemaining.abs()}d'
        : reminder.daysRemaining == 0
        ? 'Due today'
        : 'In ${reminder.daysRemaining}d';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: badgeColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            reminder.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: reminder.isOverdue
                                ? AppColors.danger.withValues(alpha: 0.12)
                                : badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            dueLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: reminder.isOverdue
                                  ? AppColors.danger
                                  : badgeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reminder.body,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${reminder.type.label} • ${AppFormatters.shortDateTime(reminder.dueAt.toIso8601String())}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
