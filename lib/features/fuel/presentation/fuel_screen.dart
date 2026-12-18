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
import '../domain/fuel_transaction.dart';
import 'fuel_providers.dart';

class FuelScreen extends ConsumerStatefulWidget {
  const FuelScreen({super.key});

  @override
  ConsumerState<FuelScreen> createState() => _FuelScreenState();
}

class _FuelScreenState extends ConsumerState<FuelScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(fuelFilterProvider).search,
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
    final canManage = user?.canManageModule(AppModule.fuel) ?? false;
    final filter = ref.watch(fuelFilterProvider);
    final transactionsAsync = ref.watch(fuelTransactionsProvider);
    final summaryAsync = ref.watch(fuelSummaryProvider);

    return AppShellScaffold(
      currentModule: AppModule.fuel,
      actions: [
        if (canManage)
          IconButton(
            tooltip: 'Log Fuel',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/fuel/new'),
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
                    hintText: 'Search plate, fuel type, trip code, or notes...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: filter.search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(fuelFilterProvider.notifier)
                                  .setSearch('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) =>
                      ref.read(fuelFilterProvider.notifier).setSearch(value),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All Types'),
                        selected: filter.fuelType.isEmpty,
                        onSelected: (_) => ref
                            .read(fuelFilterProvider.notifier)
                            .setFuelType(''),
                      ),
                      const SizedBox(width: 8),
                      for (final type in FuelTransaction.fuelTypes) ...[
                        FilterChip(
                          label: Text(type),
                          selected: filter.fuelType == type,
                          onSelected: (_) => ref
                              .read(fuelFilterProvider.notifier)
                              .setFuelType(filter.fuelType == type ? '' : type),
                        ),
                        const SizedBox(width: 8),
                      ],
                      ActionChip(
                        avatar: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          filter.datePrefix.isEmpty
                              ? 'Date'
                              : filter.datePrefix,
                        ),
                        onPressed: () => _pickDateFilter(filter.datePrefix),
                      ),
                      const SizedBox(width: 8),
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
                      if (filter.fuelType.isNotEmpty ||
                          filter.datePrefix.isNotEmpty ||
                          filter.vehicleId != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            ref.read(fuelFilterProvider.notifier).clearAll();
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
            child: transactionsAsync.when(
              loading: () =>
                  const AppLoadingView(message: 'Loading fuel history...'),
              error: (err, _) => AppErrorView(
                message: err.toString(),
                onRetry: () {
                  ref.invalidate(fuelTransactionsProvider);
                  ref.invalidate(fuelSummaryProvider);
                },
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const AppEmptyView(
                    icon: Icons.local_gas_station_outlined,
                    title: 'No fuel transactions',
                    subtitle:
                        'Log a fuel refill or adjust your active filters.',
                  );
                }

                return RefreshIndicator(
                  color: AppColors.emerald,
                  onRefresh: () {
                    ref.invalidate(fuelSummaryProvider);
                    return ref.refresh(fuelTransactionsProvider.future);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _FuelSummaryBanner(summaryAsync: summaryAsync);
                      }
                      final tx = items[index - 1];
                      return _FuelCard(
                        transaction: tx,
                        onTap: () => context.push('/fuel/${tx.id}'),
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

  Future<void> _pickDateFilter(String currentPrefix) async {
    if (currentPrefix.isNotEmpty) {
      ref.read(fuelFilterProvider.notifier).setDatePrefix('');
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      ref
          .read(fuelFilterProvider.notifier)
          .setDatePrefix(AppFormatters.formatDateInput(picked));
    }
  }

  Future<void> _showVehicleFilterSheet() async {
    final vehicles = await ref
        .read(vehicleRepositoryProvider)
        .fetchVehicles(includeArchived: true);
    if (!mounted) return;

    var selectedVehicleId = ref.read(fuelFilterProvider).vehicleId;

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
                      .read(fuelFilterProvider.notifier)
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

class _FuelSummaryBanner extends StatelessWidget {
  const _FuelSummaryBanner({required this.summaryAsync});

  final AsyncValue<FuelSummary> summaryAsync;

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
                      'Total Fuel Cost',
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
                    '${AppFormatters.number(summary.totalLiters)} L',
                    style: const TextStyle(
                      color: AppColors.emeraldLight,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${summary.transactionCount} refills',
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

class _FuelCard extends StatelessWidget {
  const _FuelCard({required this.transaction, required this.onTap});

  final FuelTransaction transaction;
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
                      '${transaction.vehiclePlate} • ${transaction.vehicleDisplayName}${transaction.vehicleIsArchived ? ' (Archived)' : ''}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.emeraldLight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      transaction.fuelType,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.emerald,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${AppFormatters.number(transaction.liters)} L × ${AppFormatters.currency(transaction.pricePerLiter)}/L',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Date: ${AppFormatters.shortDateTime(transaction.filledAt)} • ${AppFormatters.number(transaction.odometerKm)} km${transaction.tripCode != null ? ' • ${transaction.tripCode}' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppFormatters.currency(transaction.totalCost),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.emerald,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
