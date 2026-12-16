import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/presentation/dashboard_provider.dart';
import '../data/sqlite_driver_repository.dart';
import '../domain/driver.dart';
import '../domain/driver_repository.dart';

final driverRepositoryProvider = Provider<DriverRepository>((ref) {
  return SqliteDriverRepository(appDatabase: ref.watch(appDatabaseProvider));
});

class DriverFilter {
  const DriverFilter({
    this.search = '',
    this.status,
    this.includeArchived = false,
  });

  final String search;
  final DriverStatus? status;
  final bool includeArchived;

  DriverFilter copyWith({
    String? search,
    DriverStatus? status,
    bool clearStatus = false,
    bool? includeArchived,
  }) {
    return DriverFilter(
      search: search ?? this.search,
      status: clearStatus ? null : (status ?? this.status),
      includeArchived: includeArchived ?? this.includeArchived,
    );
  }
}

class DriverFilterNotifier extends Notifier<DriverFilter> {
  @override
  DriverFilter build() => const DriverFilter();

  void setSearch(String value) => state = state.copyWith(search: value);

  void setStatus(DriverStatus? status) =>
      state = state.copyWith(status: status, clearStatus: status == null);

  void setIncludeArchived(bool value) =>
      state = state.copyWith(includeArchived: value);
}

final driverFilterProvider =
    NotifierProvider<DriverFilterNotifier, DriverFilter>(
      DriverFilterNotifier.new,
    );

final driversListProvider = FutureProvider.autoDispose<List<Driver>>((ref) {
  final repo = ref.watch(driverRepositoryProvider);
  final filter = ref.watch(driverFilterProvider);
  return repo.fetchDrivers(
    search: filter.search,
    status: filter.status,
    includeArchived: filter.includeArchived,
  );
});

final driverDetailProvider = FutureProvider.autoDispose.family<Driver?, int>((
  ref,
  id,
) {
  return ref.watch(driverRepositoryProvider).getDriverById(id);
});

final linkableDriverUsersProvider = FutureProvider.autoDispose
    .family<List<DriverUserOption>, int?>((ref, currentUserId) {
      return ref
          .watch(driverRepositoryProvider)
          .fetchLinkableDriverUsers(currentDriverUserId: currentUserId);
    });

void invalidateDriverData(WidgetRef ref, [int? driverId]) {
  ref.invalidate(driversListProvider);
  ref.invalidate(dashboardSummaryProvider);
  if (driverId != null) {
    ref.invalidate(driverDetailProvider(driverId));
  }
}
