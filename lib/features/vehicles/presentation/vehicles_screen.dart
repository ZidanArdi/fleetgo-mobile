import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/vehicle.dart';
import 'vehicle_providers.dart';
import 'vehicle_status_badge.dart';

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key});

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(vehicleFilterProvider).search,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    final canManage = user?.canManageModule(AppModule.vehicles) ?? false;
    final filter = ref.watch(vehicleFilterProvider);
    final vehiclesAsync = ref.watch(vehiclesListProvider);

    return AppShellScaffold(
      currentModule: AppModule.vehicles,
      actions: [
        if (canManage)
          IconButton(
            tooltip: 'Add Vehicle',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/vehicles/new'),
          ),
      ],
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search plate, brand, model, or type...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: filter.search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(vehicleFilterProvider.notifier)
                                  .setSearch('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) =>
                      ref.read(vehicleFilterProvider.notifier).setSearch(value),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: filter.status == null,
                        onSelected: (_) => ref
                            .read(vehicleFilterProvider.notifier)
                            .setStatus(null),
                      ),
                      const SizedBox(width: 8),
                      for (final status in VehicleStatus.values) ...[
                        FilterChip(
                          label: Text(status.label),
                          selected: filter.status == status,
                          onSelected: (_) => ref
                              .read(vehicleFilterProvider.notifier)
                              .setStatus(
                                filter.status == status ? null : status,
                              ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      FilterChip(
                        label: const Text('Archived'),
                        selected: filter.includeArchived,
                        onSelected: (selected) => ref
                            .read(vehicleFilterProvider.notifier)
                            .setIncludeArchived(selected),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: vehiclesAsync.when(
              loading: () =>
                  const AppLoadingView(message: 'Loading vehicles...'),
              error: (err, _) => AppErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(vehiclesListProvider),
              ),
              data: (vehicles) {
                if (vehicles.isEmpty) {
                  return AppEmptyView(
                    icon: Icons.local_shipping_outlined,
                    title: 'No vehicles found',
                    subtitle: filter.search.isNotEmpty || filter.status != null
                        ? 'Try adjusting your search or filter criteria.'
                        : 'Add your first fleet vehicle to get started.',
                  );
                }

                return RefreshIndicator(
                  color: AppColors.emerald,
                  onRefresh: () async =>
                      ref.refresh(vehiclesListProvider.future),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: vehicles.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final vehicle = vehicles[index];
                      return _VehicleCard(
                        vehicle: vehicle,
                        onTap: () => context.push('/vehicles/${vehicle.id}'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicle, required this.onTap});

  final Vehicle vehicle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: vehicle.isArchived
                      ? AppColors.border
                      : AppColors.emeraldLight.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.local_shipping_outlined,
                  color: vehicle.isArchived
                      ? AppColors.textSecondary
                      : AppColors.navy,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            vehicle.plateNumber,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        VehicleStatusBadge(status: vehicle.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${vehicle.displayName} • ${vehicle.type}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Capacity: ${vehicle.formattedCapacity} • Odometer: ${vehicle.odometerKm} km${vehicle.isArchived ? ' • Archived' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
