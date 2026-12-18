import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/presentation/dashboard_provider.dart';
import '../../trips/presentation/trip_providers.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../data/sqlite_maintenance_repository.dart';
import '../domain/maintenance_record.dart';
import '../domain/maintenance_repository.dart';

final maintenanceRepositoryProvider = Provider<MaintenanceRepository>((ref) {
  return SqliteMaintenanceRepository(
    appDatabase: ref.watch(appDatabaseProvider),
  );
});

class MaintenanceFilter {
  const MaintenanceFilter({this.search = '', this.status, this.vehicleId});

  final String search;
  final MaintenanceStatus? status;
  final int? vehicleId;

  MaintenanceFilter copyWith({
    String? search,
    MaintenanceStatus? status,
    bool clearStatus = false,
    int? vehicleId,
    bool clearVehicle = false,
  }) {
    return MaintenanceFilter(
      search: search ?? this.search,
      status: clearStatus ? null : (status ?? this.status),
      vehicleId: clearVehicle ? null : (vehicleId ?? this.vehicleId),
    );
  }
}

class MaintenanceFilterNotifier extends Notifier<MaintenanceFilter> {
  @override
  MaintenanceFilter build() => const MaintenanceFilter();

  void setSearch(String value) => state = state.copyWith(search: value);

  void setStatus(MaintenanceStatus? status) =>
      state = state.copyWith(status: status, clearStatus: status == null);

  void setVehicleId(int? vehicleId) => state = state.copyWith(
    vehicleId: vehicleId,
    clearVehicle: vehicleId == null,
  );

  void clearAll() => state = const MaintenanceFilter();
}

final maintenanceFilterProvider =
    NotifierProvider<MaintenanceFilterNotifier, MaintenanceFilter>(
      MaintenanceFilterNotifier.new,
    );

final maintenanceRecordsProvider =
    FutureProvider.autoDispose<List<MaintenanceRecord>>((ref) {
      final repo = ref.watch(maintenanceRepositoryProvider);
      final filter = ref.watch(maintenanceFilterProvider);
      return repo.fetchRecords(
        search: filter.search,
        status: filter.status,
        vehicleId: filter.vehicleId,
      );
    });

final maintenanceSummaryProvider =
    FutureProvider.autoDispose<MaintenanceSummary>((ref) {
      final repo = ref.watch(maintenanceRepositoryProvider);
      final filter = ref.watch(maintenanceFilterProvider);
      return repo.fetchSummary(
        search: filter.search,
        status: filter.status,
        vehicleId: filter.vehicleId,
      );
    });

final maintenanceDetailProvider = FutureProvider.autoDispose
    .family<MaintenanceRecord?, int>((ref, id) {
      return ref.watch(maintenanceRepositoryProvider).getRecordById(id);
    });

void invalidateMaintenanceData(WidgetRef ref, [int? recordId]) {
  ref.invalidate(maintenanceRecordsProvider);
  ref.invalidate(maintenanceSummaryProvider);
  ref.invalidate(vehiclesListProvider);
  ref.invalidate(dashboardSummaryProvider);
  ref.invalidate(assignableVehiclesProvider);
  if (recordId != null) {
    ref.invalidate(maintenanceDetailProvider(recordId));
  }
}
