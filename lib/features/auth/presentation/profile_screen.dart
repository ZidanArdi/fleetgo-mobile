import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../dashboard/presentation/dashboard_provider.dart';
import '../../drivers/presentation/driver_providers.dart';
import '../../expenses/presentation/expense_providers.dart';
import '../../fuel/presentation/fuel_providers.dart';
import '../../maintenance/presentation/maintenance_providers.dart';
import '../../notifications/presentation/notification_providers.dart';
import '../../reports/presentation/report_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import 'auth_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) {
      return const AppShellScaffold(
        currentModule: AppModule.profile,
        body: AppEmptyView(
          title: 'No active session',
          subtitle: 'Please sign in to view your profile.',
        ),
      );
    }

    return AppShellScaffold(
      currentModule: AppModule.profile,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.navy,
                    child: Text(
                      user.fullName.isNotEmpty
                          ? user.fullName[0].toUpperCase()
                          : 'U',
                      style: const TextStyle(
                        color: AppColors.emerald,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.email,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.emeraldLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Role: ${user.role.label}',
                            style: const TextStyle(
                              color: AppColors.emerald,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Role Permissions',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  for (final module in user.allowedModules)
                    if (module != AppModule.profile)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(
                          iconForModule(module),
                          color: AppColors.emerald,
                          size: 20,
                        ),
                        title: Text(module.title),
                        subtitle: Text(user.accessSummaryFor(module)),
                      ),
                ],
              ),
            ),
          ),
          if (user.role == UserRole.admin) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset Demo Data'),
              onPressed: () => _confirmResetDemo(context, ref),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmResetDemo(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Demo Data?'),
        content: const Text(
          'This will erase all locally added or modified FleetGo records and restore the synthetic demo dataset.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset Data'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(authControllerProvider.notifier).resetDemoData();
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(vehiclesListProvider);
      ref.invalidate(driversListProvider);
      ref.invalidate(tripsListProvider);
      ref.invalidate(tripOptionsProvider);
      ref.invalidate(maintenanceRecordsProvider);
      ref.invalidate(maintenanceSummaryProvider);
      ref.invalidate(fuelTransactionsProvider);
      ref.invalidate(fuelSummaryProvider);
      ref.invalidate(expensesListProvider);
      ref.invalidate(expenseSummaryProvider);
      ref.invalidate(operationalReportProvider);
      ref.invalidate(upcomingRemindersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Demo dataset restored.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(error.toString()),
          ),
        );
      }
    }
  }
}
