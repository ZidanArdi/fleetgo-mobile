import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/driver.dart';
import 'driver_providers.dart';
import 'driver_status_badge.dart';

class DriverDetailScreen extends ConsumerWidget {
  const DriverDetailScreen({super.key, required this.driverId});

  final int driverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final canManage = user?.canManageModule(AppModule.drivers) ?? false;
    final driverAsync = ref.watch(driverDetailProvider(driverId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Details'),
        actions: [
          if (canManage && driverAsync.value != null)
            IconButton(
              tooltip: 'Edit Driver',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/drivers/$driverId/edit'),
            ),
        ],
      ),
      body: driverAsync.when(
        loading: () => const AppLoadingView(message: 'Loading driver...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(driverDetailProvider(driverId)),
        ),
        data: (driver) {
          if (driver == null) {
            return const AppEmptyView(
              icon: Icons.badge_outlined,
              title: 'Driver not found',
              subtitle: 'The requested driver record could not be located.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              driver.fullName,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          DriverStatusBadge(status: driver.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${driver.licenseType} • ${driver.licenseNumber}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (driver.isLicenseExpired ||
                          driver.isLicenseExpiringSoon) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (driver.isLicenseExpired
                                        ? AppColors.danger
                                        : AppColors.warning)
                                    .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            driver.isLicenseExpired
                                ? 'Driver license has expired (${driver.licenseExpiry}).'
                                : 'Driver license expires soon (${driver.licenseExpiry}).',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: driver.isLicenseExpired
                                  ? AppColors.danger
                                  : AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Driver Profile',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(label: 'Phone', value: driver.phone),
                      _DetailRow(
                        label: 'Address',
                        value: driver.address.isEmpty ? '-' : driver.address,
                      ),
                      _DetailRow(
                        label: 'License Type',
                        value: driver.licenseType,
                      ),
                      _DetailRow(
                        label: 'License No.',
                        value: driver.licenseNumber,
                      ),
                      _DetailRow(
                        label: 'License Expiry',
                        value: driver.licenseExpiry,
                      ),
                      _DetailRow(
                        label: 'Linked Account',
                        value: driver.linkedUserEmail ?? 'Not linked',
                      ),
                    ],
                  ),
                ),
              ),
              if (canManage) ...[
                const SizedBox(height: 20),
                if (!driver.isArchived)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.archive_outlined),
                    label: const Text('Deactivate / Archive Driver'),
                    onPressed: () => _confirmArchive(context, ref, driver),
                  )
                else
                  FilledButton.icon(
                    icon: const Icon(Icons.unarchive_outlined),
                    label: const Text('Restore Driver'),
                    onPressed: () => _restoreDriver(context, ref, driver.id),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmArchive(
    BuildContext context,
    WidgetRef ref,
    Driver driver,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive Driver?'),
        content: Text(
          '${driver.fullName} will be marked Inactive and hidden from active driver lists. Existing trip history is preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(driverRepositoryProvider).archiveDriver(driver.id);
      invalidateDriverData(ref, driver.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${driver.fullName} archived.')));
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

  Future<void> _restoreDriver(
    BuildContext context,
    WidgetRef ref,
    int id,
  ) async {
    try {
      await ref.read(driverRepositoryProvider).restoreDriver(id);
      invalidateDriverData(ref, id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Driver restored.')));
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
