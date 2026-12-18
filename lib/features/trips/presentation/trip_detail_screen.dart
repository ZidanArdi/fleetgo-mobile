import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/trip.dart';
import 'trip_providers.dart';
import 'trip_status_badge.dart';

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final int tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final isDispatcher =
        user != null &&
        (user.role == UserRole.admin || user.role == UserRole.manager);
    final tripAsync = ref.watch(tripDetailProvider(tripId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip Details'),
        actions: [
          if (isDispatcher && tripAsync.value?.canEdit == true)
            IconButton(
              tooltip: 'Edit Trip',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/trips/$tripId/edit'),
            ),
        ],
      ),
      body: tripAsync.when(
        loading: () => const AppLoadingView(message: 'Loading trip...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(tripDetailProvider(tripId)),
        ),
        data: (trip) {
          if (trip == null) {
            return const AppEmptyView(
              icon: Icons.route_outlined,
              title: 'Trip not found',
              subtitle: 'The requested trip record could not be located.',
            );
          }

          final isAssignedDriver =
              user != null &&
              user.role == UserRole.driver &&
              trip.driverUserId == user.id;
          final canUpdateProgress = isDispatcher || isAssignedDriver;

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
                              trip.tripCode,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          TripStatusBadge(status: trip.status),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${trip.origin} → ${trip.destination}',
                        style: Theme.of(context).textTheme.titleMedium,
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
                        'Assignment & Schedule',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(
                        label: 'Vehicle',
                        value:
                            '${trip.vehiclePlate} (${trip.vehicleDisplayName})',
                      ),
                      _DetailRow(label: 'Driver', value: trip.driverName),
                      _DetailRow(
                        label: 'Scheduled',
                        value: _formatTimestamp(trip.scheduledAt),
                      ),
                      if (trip.startedAt != null)
                        _DetailRow(
                          label: 'Started',
                          value: _formatTimestamp(trip.startedAt!),
                        ),
                      if (trip.completedAt != null)
                        _DetailRow(
                          label: 'Completed',
                          value: _formatTimestamp(trip.completedAt!),
                        ),
                      _DetailRow(
                        label: 'Start Odometer',
                        value: trip.startOdometer != null
                            ? '${trip.startOdometer} km'
                            : '-',
                      ),
                      _DetailRow(
                        label: 'End Odometer',
                        value: trip.endOdometer != null
                            ? '${trip.endOdometer} km'
                            : '-',
                      ),
                      if (trip.distanceKm != null)
                        _DetailRow(
                          label: 'Distance',
                          value: '${trip.distanceKm} km',
                        ),
                      if (trip.notes != null)
                        _DetailRow(label: 'Notes', value: trip.notes!),
                    ],
                  ),
                ),
              ),
              if (canUpdateProgress && (trip.canStart || trip.canComplete)) ...[
                const SizedBox(height: 18),
                if (trip.canStart)
                  FilledButton.icon(
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: const Text('Start Trip'),
                    onPressed: () => _handleStartTrip(context, ref, trip),
                  ),
                if (trip.canComplete)
                  FilledButton.icon(
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Complete Trip'),
                    onPressed: () => _handleCompleteTrip(context, ref, trip),
                  ),
              ],
              if (isDispatcher && trip.canCancel) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel Trip'),
                  onPressed: () => _handleCancelTrip(context, ref, trip),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String _formatTimestamp(String iso) {
    return iso.length >= 16 ? iso.substring(0, 16).replaceFirst('T', ' ') : iso;
  }

  Future<void> _handleStartTrip(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final odoController = TextEditingController(
      text: trip.startOdometer?.toString() ?? '',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start Trip?'),
        content: TextField(
          controller: odoController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Start Odometer (km)',
            hintText: 'Leave blank to use vehicle odometer',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Start Trip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final parsedOdo = odoController.text.trim().isEmpty
        ? null
        : int.tryParse(odoController.text.trim());
    if (odoController.text.trim().isNotEmpty && parsedOdo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.danger,
          content: Text('Enter a valid integer odometer reading.'),
        ),
      );
      return;
    }

    try {
      await ref
          .read(tripRepositoryProvider)
          .startTrip(trip.id, startOdometer: parsedOdo);
      invalidateTripData(ref, trip.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${trip.tripCode} is now In Progress.')),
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

  Future<void> _handleCompleteTrip(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final odoController = TextEditingController(
      text: trip.startOdometer?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Trip'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: odoController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'End Odometer (km) *',
              helperText: trip.startOdometer != null
                  ? 'Must be >= ${trip.startOdometer} km'
                  : null,
            ),
            validator: (v) {
              final val = int.tryParse(v?.trim() ?? '');
              if (val == null || val < 0) return 'Enter a valid odometer';
              if (trip.startOdometer != null && val < trip.startOdometer!) {
                return 'Cannot be < ${trip.startOdometer}';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Complete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(tripRepositoryProvider)
          .completeTrip(
            trip.id,
            endOdometer: int.parse(odoController.text.trim()),
          );
      invalidateTripData(ref, trip.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${trip.tripCode} completed.')));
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

  Future<void> _handleCancelTrip(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Trip?'),
        content: Text(
          '${trip.tripCode} will be marked Cancelled and kept in trip history. Assigned vehicle and driver will become available.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Trip'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel Trip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(tripRepositoryProvider).cancelTrip(trip.id);
      invalidateTripData(ref, trip.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${trip.tripCode} cancelled.')));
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
