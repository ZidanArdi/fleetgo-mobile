import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/presentation/dashboard_provider.dart';
import '../data/sqlite_vehicle_repository.dart';
import '../domain/vehicle.dart';
import '../domain/vehicle_repository.dart';

final vehicleRepositoryProvider = Provider<VehicleRepository>((ref) {
  return SqliteVehicleRepository(appDatabase: ref.watch(appDatabaseProvider));
});

class VehicleFilter {
  const VehicleFilter({
    this.search = '',
    this.status,
    this.includeArchived = false,
  });

  final String search;
  final VehicleStatus? status;
  final bool includeArchived;

  VehicleFilter copyWith({
    String? search,
    VehicleStatus? status,
    bool clearStatus = false,
    bool? includeArchived,
  }) {
    return VehicleFilter(
      search: search ?? this.search,
      status: clearStatus ? null : (status ?? this.status),
      includeArchived: includeArchived ?? this.includeArchived,
    );
  }
}

class VehicleFilterNotifier extends Notifier<VehicleFilter> {
  @override
  VehicleFilter build() => const VehicleFilter();

  void setSearch(String value) => state = state.copyWith(search: value);

  void setStatus(VehicleStatus? status) =>
      state = state.copyWith(status: status, clearStatus: status == null);

  void setIncludeArchived(bool value) =>
      state = state.copyWith(includeArchived: value);
}

final vehicleFilterProvider =
    NotifierProvider<VehicleFilterNotifier, VehicleFilter>(
      VehicleFilterNotifier.new,
    );

final vehiclesListProvider = FutureProvider.autoDispose<List<Vehicle>>((ref) {
  final repo = ref.watch(vehicleRepositoryProvider);
  final filter = ref.watch(vehicleFilterProvider);
  return repo.fetchVehicles(
    search: filter.search,
    status: filter.status,
    includeArchived: filter.includeArchived,
  );
});

final vehicleDetailProvider = FutureProvider.autoDispose.family<Vehicle?, int>((
  ref,
  id,
) {
  return ref.watch(vehicleRepositoryProvider).getVehicleById(id);
});

final vehiclesOptionsProvider = FutureProvider.autoDispose
    .family<List<Vehicle>, bool>((ref, includeArchived) {
      return ref
          .watch(vehicleRepositoryProvider)
          .fetchVehicles(includeArchived: includeArchived);
    });

void invalidateVehicleData(WidgetRef ref, [int? vehicleId]) {
  ref.invalidate(vehiclesListProvider);
  ref.invalidate(vehiclesOptionsProvider);
  ref.invalidate(dashboardSummaryProvider);
  if (vehicleId != null) {
    ref.invalidate(vehicleDetailProvider(vehicleId));
  }
}
