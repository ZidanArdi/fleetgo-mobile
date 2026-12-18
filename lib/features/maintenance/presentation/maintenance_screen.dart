import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../domain/maintenance_record.dart';
import 'maintenance_providers.dart';
import 'maintenance_status_badge.dart';

class MaintenanceScreen extends ConsumerStatefulWidget {
  const MaintenanceScreen({super.key});

  @override
  ConsumerState<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends ConsumerState<MaintenanceScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(maintenanceFilterProvider).search,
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
    final canManage = user?.canManageModule(AppModule.maintenance) ?? false;
    final filter = ref.watch(maintenanceFilterProvider);
    final recordsAsync = ref.watch(maintenanceRecordsProvider);
    final summaryAsync = ref.watch(maintenanceSummaryProvider);

    return AppShellScaffold(
      currentModule: AppModule.maintenance,
      actions: [
        if (canManage)
          IconButton(
            tooltip: 'Add Maintenance',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/maintenance/new'),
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
                    hintText: 'Search service type, workshop, or plate...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: filter.search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(maintenanceFilterProvider.notifier)
                                  .setSearch('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) => ref
                      .read(maintenanceFilterProvider.notifier)
                      .setSearch(value),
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
                            .read(maintenanceFilterProvider.notifier)
                            .setStatus(null),
                      ),
                      const SizedBox(width: 8),
                      for (final status in MaintenanceStatus.values) ...[
                        FilterChip(
                          label: Text(status.label),
                          selected: filter.status == status,
                          onSelected: (_) => ref
                              .read(maintenanceFilterProvider.notifier)
                              .setStatus(
                                filter.status == status ? null : status,
                              ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      ActionChip(
                        avatar: const Icon(
                          Icons.local_shipping_outlined,
                          size: 16,
                        ),
                        label: Text(
                          filter.vehicleId != null
                              ? 'Vehicle Filtered'
                              : 'Vehicle',
                        ),
                        onPressed: _showVehicleFilterSheet,
                      ),
                      if (filter.status != null ||
                          filter.vehicleId != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(maintenanceFilterProvider.notifier)
                                .clearAll();
                          },
                          child: const Text('Reset'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: recordsAsync.when(
              loading: () => const AppLoadingView(
                message: 'Loading maintenance records...',
              ),
              error: (err, _) => AppErrorView(
                message: err.toString(),
                onRetry: () {
                  ref.invalidate(maintenanceRecordsProvider);
                  ref.invalidate(maintenanceSummaryProvider);
                },
              ),
              data: (records) {
                if (records.isEmpty) {
                  return const AppEmptyView(
                    icon: Icons.build_outlined,
                    title: 'No maintenance records',
                    subtitle: 'Add a maintenance entry or adjust your active filters.',
                  );
                }

                return RefreshIndicator(
                  color: AppColors.emerald,
                  onRefresh: () {
                    ref.invalidate(maintenanceSummaryProvider);
                    return ref.refresh(maintenanceRecordsProvider.future);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: records.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _MaintenanceSummaryBanner(
                          summaryAsync: summaryAsync,
                        );
                      }
                      final record = records[index - 1];
                      return _MaintenanceCard(
                        record: record,
                        onTap: () => context.push('/maintenance/${record.id}'),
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

  Future<void> _showVehicleFilterSheet() async {
    final vehicles = await ref
        .read(vehicleRepositoryProvider)
        .fetchVehicles(includeArchived: true);
    if (!mounted) return;

    var selectedVehicleId = ref.read(maintenanceFilterProvider).vehicleId;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Filter by Vehicle',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int?>(
                initialValue: selectedVehicleId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Vehicle'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('All vehicles'),
                  ),
                  for (final v in vehicles)
                    DropdownMenuItem<int?>(
                      value: v.id,
                      child: Text(
                        '${v.plateNumber} • ${v.brand} ${v.model}${v.isArchived ? ' (Archived)' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (val) =>
                    setSheetState(() => selectedVehicleId = val),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  ref
                      .read(maintenanceFilterProvider.notifier)
                      .setVehicleId(selectedVehicleId);
                  Navigator.of(ctx).pop();
                },
                child: const Text('Apply Filter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MaintenanceSummaryBanner extends StatelessWidget {
  const _MaintenanceSummaryBanner({required this.summaryAsync});

  final AsyncValue<MaintenanceSummary> summaryAsync;

  @override
  Widget build(BuildContext context) {
    return summaryAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (summary) => Card(
        color: AppColors.navy,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Maintenance Cost',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppFormatters.currency(summary.totalCost),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${summary.recordCount} records',
                    style: const TextStyle(
                      color: AppColors.emeraldLight,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${summary.inProgressCount} active • ${summary.scheduledCount} scheduled',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MaintenanceCard extends StatelessWidget {
  const _MaintenanceCard({required this.record, required this.onTap});

  final MaintenanceRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      record.serviceType,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  MaintenanceStatusBadge(status: record.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${record.vehiclePlate} • ${record.vehicleDisplayName}${record.vehicleIsArchived ? ' (Archived)' : ''}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Date: ${AppFormatters.shortDate(record.serviceDate)} • ${AppFormatters.number(record.odometerKm)} km${record.workshop != null ? ' • ${record.workshop}' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppFormatters.currency(record.cost),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emerald,
                    ),
                  ),
                  if (record.nextServiceDate != null)
                    Text(
                      'Next service: ${AppFormatters.shortDate(record.nextServiceDate!)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
