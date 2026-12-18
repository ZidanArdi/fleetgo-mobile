import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/maintenance_record.dart';
import 'maintenance_providers.dart';
import 'maintenance_status_badge.dart';

class MaintenanceDetailScreen extends ConsumerWidget {
  const MaintenanceDetailScreen({super.key, required this.recordId});

  final int recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final canManage = user?.canManageModule(AppModule.maintenance) ?? false;
    final recordAsync = ref.watch(maintenanceDetailProvider(recordId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintenance Details'),
        actions: [
          if (canManage && recordAsync.value?.canEdit == true)
            IconButton(
              tooltip: 'Edit Maintenance',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/maintenance/$recordId/edit'),
            ),
        ],
      ),
      body: recordAsync.when(
        loading: () => const AppLoadingView(message: 'Loading maintenance...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(maintenanceDetailProvider(recordId)),
        ),
        data: (record) {
          if (record == null) {
            return const AppEmptyView(
              icon: Icons.build_outlined,
              title: 'Maintenance record not found',
              subtitle: 'The requested maintenance entry could not be found.',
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
                              record.serviceType,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          MaintenanceStatusBadge(status: record.status),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${record.vehiclePlate} • ${record.vehicleDisplayName}${record.vehicleIsArchived ? ' (Archived)' : ''}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppFormatters.currency(record.cost),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.emerald,
                        ),
                      ),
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
                        'Service Information',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(
                        label: 'Service Date',
                        value: AppFormatters.shortDate(record.serviceDate),
                      ),
                      _DetailRow(
                        label: 'Odometer',
                        value: '${AppFormatters.number(record.odometerKm)} km',
                      ),
                      _DetailRow(
                        label: 'Workshop',
                        value: record.workshop ?? '-',
                      ),
                      _DetailRow(
                        label: 'Next Service',
                        value: record.nextServiceDate != null
                            ? AppFormatters.shortDate(record.nextServiceDate!)
                            : '-',
                      ),
                      if (record.description != null)
                        _DetailRow(
                          label: 'Description',
                          value: record.description!,
                        ),
                    ],
                  ),
                ),
              ),
              if (canManage) ...[
                const SizedBox(height: 18),
                if (record.status == MaintenanceStatus.scheduled) ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.build_circle_outlined),
                    label: const Text('Start Maintenance'),
                    onPressed: () => _updateStatus(
                      context,
                      ref,
                      record,
                      MaintenanceStatus.inProgress,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (record.status == MaintenanceStatus.scheduled ||
                    record.status == MaintenanceStatus.inProgress) ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Mark Completed'),
                    onPressed: () => _updateStatus(
                      context,
                      ref,
                      record,
                      MaintenanceStatus.completed,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel Maintenance'),
                    onPressed: () => _updateStatus(
                      context,
                      ref,
                      record,
                      MaintenanceStatus.cancelled,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove Record'),
                  onPressed: () => _confirmDelete(context, ref, record),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _updateStatus(
    BuildContext context,
    WidgetRef ref,
    MaintenanceRecord record,
    MaintenanceStatus nextStatus,
  ) async {
    try {
      await ref
          .read(maintenanceRepositoryProvider)
          .updateStatus(record.id, nextStatus);
      invalidateMaintenanceData(ref, record.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Maintenance marked as ${nextStatus.label}.')),
        );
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

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    MaintenanceRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Maintenance Record?'),
        content: Text(
          'Remove "${record.serviceType}" for ${record.vehiclePlate}? If it was in progress, the vehicle status will return to Available.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(maintenanceRepositoryProvider).deleteRecord(record.id);
      invalidateMaintenanceData(ref, record.id);
      if (context.mounted) context.pop();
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
            width: 115,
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
