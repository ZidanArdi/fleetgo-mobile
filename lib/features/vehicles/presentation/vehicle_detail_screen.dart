import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/vehicle.dart';
import 'vehicle_providers.dart';
import 'vehicle_status_badge.dart';

class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});

  final int vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final canManage = user?.canManageModule(AppModule.vehicles) ?? false;
    final vehicleAsync = ref.watch(vehicleDetailProvider(vehicleId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vehicle Details'),
        actions: [
          if (canManage && vehicleAsync.value != null)
            IconButton(
              tooltip: 'Edit Vehicle',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/vehicles/$vehicleId/edit'),
            ),
        ],
      ),
      body: vehicleAsync.when(
        loading: () => const AppLoadingView(message: 'Loading vehicle...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(vehicleDetailProvider(vehicleId)),
        ),
        data: (vehicle) {
          if (vehicle == null) {
            return const AppEmptyView(
              icon: Icons.local_shipping_outlined,
              title: 'Vehicle not found',
              subtitle: 'The requested vehicle record could not be located.',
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
                              vehicle.plateNumber,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          VehicleStatusBadge(status: vehicle.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        vehicle.displayName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (vehicle.isArchived) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Archived unit (preserved for historical records)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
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
                        'Specifications & Status',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(label: 'Brand', value: vehicle.brand),
                      _DetailRow(label: 'Model', value: vehicle.model),
                      _DetailRow(label: 'Year', value: '${vehicle.year}'),
                      _DetailRow(label: 'Type', value: vehicle.type),
                      _DetailRow(
                        label: 'Capacity',
                        value: vehicle.formattedCapacity,
                      ),
                      _DetailRow(
                        label: 'Odometer',
                        value: '${vehicle.odometerKm} km',
                      ),
                      if (vehicle.taxExpiryDate != null)
                        _DetailRow(
                          label: 'Tax Expiry',
                          value: vehicle.taxExpiryDate!,
                        ),
                      if (vehicle.notes != null)
                        _DetailRow(label: 'Notes', value: vehicle.notes!),
                    ],
                  ),
                ),
              ),
              if (canManage) ...[
                const SizedBox(height: 20),
                if (!vehicle.isArchived)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.archive_outlined),
                    label: const Text('Archive Vehicle'),
                    onPressed: () => _confirmArchive(context, ref, vehicle),
                  )
                else
                  FilledButton.icon(
                    icon: const Icon(Icons.unarchive_outlined),
                    label: const Text('Restore Vehicle'),
                    onPressed: () => _restoreVehicle(context, ref, vehicle.id),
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
    Vehicle vehicle,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive Vehicle?'),
        content: Text(
          '${vehicle.plateNumber} will be marked Inactive and hidden from active fleet lists. Existing trip and maintenance history is preserved.',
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
      await ref.read(vehicleRepositoryProvider).archiveVehicle(vehicle.id);
      invalidateVehicleData(ref, vehicle.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${vehicle.plateNumber} archived.')),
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

  Future<void> _restoreVehicle(
    BuildContext context,
    WidgetRef ref,
    int id,
  ) async {
    try {
      await ref.read(vehicleRepositoryProvider).restoreVehicle(id);
      invalidateVehicleData(ref, id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Vehicle restored.')));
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
            width: 110,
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
