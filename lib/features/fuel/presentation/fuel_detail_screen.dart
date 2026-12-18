import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/fuel_transaction.dart';
import 'fuel_providers.dart';

class FuelDetailScreen extends ConsumerWidget {
  const FuelDetailScreen({super.key, required this.transactionId});

  final int transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final canManage = user?.canManageModule(AppModule.fuel) ?? false;
    final txAsync = ref.watch(fuelDetailProvider(transactionId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fuel Transaction'),
        actions: [
          if (canManage && txAsync.value != null)
            IconButton(
              tooltip: 'Edit Fuel Transaction',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/fuel/$transactionId/edit'),
            ),
        ],
      ),
      body: txAsync.when(
        loading: () =>
            const AppLoadingView(message: 'Loading fuel transaction...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(fuelDetailProvider(transactionId)),
        ),
        data: (tx) {
          if (tx == null) {
            return const AppEmptyView(
              icon: Icons.local_gas_station_outlined,
              title: 'Transaction not found',
              subtitle: 'The requested fuel log could not be located.',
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
                      Text(
                        '${tx.vehiclePlate} • ${tx.vehicleDisplayName}${tx.vehicleIsArchived ? ' (Archived)' : ''}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tx.fuelType,
                        style: const TextStyle(
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppFormatters.currency(tx.totalCost),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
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
                        'Refill Details',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(
                        label: 'Filled At',
                        value: AppFormatters.shortDateTime(tx.filledAt),
                      ),
                      _DetailRow(
                        label: 'Volume',
                        value: '${AppFormatters.number(tx.liters)} L',
                      ),
                      _DetailRow(
                        label: 'Price / Liter',
                        value: AppFormatters.currency(tx.pricePerLiter),
                      ),
                      _DetailRow(
                        label: 'Total Cost',
                        value: AppFormatters.currency(tx.totalCost),
                      ),
                      _DetailRow(
                        label: 'Odometer',
                        value: '${AppFormatters.number(tx.odometerKm)} km',
                      ),
                      if (tx.tripCode != null)
                        _DetailRow(label: 'Trip', value: tx.tripCode!),
                      if (tx.notes != null)
                        _DetailRow(label: 'Notes', value: tx.notes!),
                    ],
                  ),
                ),
              ),
              if (canManage) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove Fuel Transaction'),
                  onPressed: () => _confirmDelete(context, ref, tx),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    FuelTransaction tx,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Fuel Transaction?'),
        content: Text(
          'Remove fuel log (${AppFormatters.number(tx.liters)} L) for ${tx.vehiclePlate}?',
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
      await ref.read(fuelRepositoryProvider).deleteTransaction(tx.id);
      invalidateFuelData(ref, tx.id);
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
