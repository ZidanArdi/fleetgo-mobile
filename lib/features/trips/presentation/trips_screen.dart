import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../drivers/presentation/driver_providers.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../domain/trip.dart';
import 'trip_providers.dart';
import 'trip_status_badge.dart';

class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(tripFilterProvider).search,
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
    final canCreate =
        user != null &&
        (user.role == UserRole.admin || user.role == UserRole.manager);
    final filter = ref.watch(tripFilterProvider);
    final tripsAsync = ref.watch(tripsListProvider);

    return AppShellScaffold(
      currentModule: AppModule.trips,
      actions: [
        if (canCreate)
          IconButton(
            tooltip: 'Schedule Trip',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/trips/new'),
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
                    hintText: 'Search trip code, route, plate, or driver...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: filter.search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(tripFilterProvider.notifier)
                                  .setSearch('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) =>
                      ref.read(tripFilterProvider.notifier).setSearch(value),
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
                            .read(tripFilterProvider.notifier)
                            .setStatus(null),
                      ),
                      const SizedBox(width: 8),
                      for (final status in TripStatus.values) ...[
                        FilterChip(
                          label: Text(status.label),
                          selected: filter.status == status,
                          onSelected: (_) => ref
                              .read(tripFilterProvider.notifier)
                              .setStatus(
                                filter.status == status ? null : status,
                              ),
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
                      if (canCreate) ...[
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.tune, size: 16),
                          label: Text(
                            (filter.vehicleId != null ||
                                    filter.driverId != null)
                                ? 'Filtered'
                                : 'Vehicle / Driver',
                          ),
                          onPressed: _showEntityFilterSheet,
                        ),
                      ],
                      if (filter.status != null ||
                          filter.datePrefix.isNotEmpty ||
                          filter.vehicleId != null ||
                          filter.driverId != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            ref.read(tripFilterProvider.notifier).clearAll();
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
            child: tripsAsync.when(
              loading: () => const AppLoadingView(message: 'Loading trips...'),
              error: (err, _) => AppErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(tripsListProvider),
              ),
              data: (trips) {
                if (trips.isEmpty) {
                  return AppEmptyView(
                    icon: Icons.route_outlined,
                    title: 'No trips found',
                    subtitle: user?.role == UserRole.driver
                        ? 'No trips are currently assigned to your driver profile.'
                        : 'Schedule a trip or adjust your active filters.',
                  );
                }

                return RefreshIndicator(
                  color: AppColors.emerald,
                  onRefresh: () async => ref.refresh(tripsListProvider.future),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: trips.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final trip = trips[index];
                      return _TripCard(
                        trip: trip,
                        onTap: () => context.push('/trips/${trip.id}'),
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
      ref.read(tripFilterProvider.notifier).setDatePrefix('');
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      ref.read(tripFilterProvider.notifier).setDatePrefix('$y-$m-$d');
    }
  }

  Future<void> _showEntityFilterSheet() async {
    final vehicles = await ref.read(vehicleRepositoryProvider).fetchVehicles();
    final drivers = await ref.read(driverRepositoryProvider).fetchDrivers();
    if (!mounted) return;

    var selectedVehicleId = ref.read(tripFilterProvider).vehicleId;
    var selectedDriverId = ref.read(tripFilterProvider).driverId;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Filter Trips', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 14),
              DropdownButtonFormField<int?>(
                initialValue: selectedVehicleId,
                decoration: const InputDecoration(labelText: 'Vehicle'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('All vehicles'),
                  ),
                  for (final v in vehicles)
                    DropdownMenuItem<int?>(
                      value: v.id,
                      child: Text('${v.plateNumber} • ${v.brand} ${v.model}'),
                    ),
                ],
                onChanged: (val) =>
                    setSheetState(() => selectedVehicleId = val),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                initialValue: selectedDriverId,
                decoration: const InputDecoration(labelText: 'Driver'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('All drivers'),
                  ),
                  for (final d in drivers)
                    DropdownMenuItem<int?>(
                      value: d.id,
                      child: Text(d.fullName),
                    ),
                ],
                onChanged: (val) => setSheetState(() => selectedDriverId = val),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  ref
                      .read(tripFilterProvider.notifier)
                      .setVehicleId(selectedVehicleId);
                  ref
                      .read(tripFilterProvider.notifier)
                      .setDriverId(selectedDriverId);
                  Navigator.of(ctx).pop();
                },
                child: const Text('Apply Filters'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip, required this.onTap});

  final Trip trip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheduledShort = trip.scheduledAt.length >= 16
        ? trip.scheduledAt.substring(0, 16).replaceFirst('T', ' ')
        : trip.scheduledAt;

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
                  Text(
                    trip.tripCode,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const Spacer(),
                  TripStatusBadge(status: trip.status),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.route_outlined,
                    size: 16,
                    color: AppColors.emerald,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${trip.origin} → ${trip.destination}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${trip.vehiclePlate} • ${trip.driverName}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Scheduled: $scheduledShort${trip.distanceKm != null ? ' • Distance: ${trip.distanceKm} km' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
