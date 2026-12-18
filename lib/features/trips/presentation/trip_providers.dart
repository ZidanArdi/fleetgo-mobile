import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/presentation/dashboard_provider.dart';
import '../../drivers/domain/driver.dart';
import '../../drivers/presentation/driver_providers.dart';
import '../../vehicles/domain/vehicle.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../data/sqlite_trip_repository.dart';
import '../domain/trip.dart';
import '../domain/trip_repository.dart';

final tripRepositoryProvider = Provider<TripRepository>((ref) {
  return SqliteTripRepository(appDatabase: ref.watch(appDatabaseProvider));
});

class TripFilter {
  const TripFilter({
    this.search = '',
    this.status,
    this.vehicleId,
    this.driverId,
    this.datePrefix = '',
  });

  final String search;
  final TripStatus? status;
  final int? vehicleId;
  final int? driverId;
  final String datePrefix;

  TripFilter copyWith({
    String? search,
    TripStatus? status,
    bool clearStatus = false,
    int? vehicleId,
    bool clearVehicle = false,
    int? driverId,
    bool clearDriver = false,
    String? datePrefix,
  }) {
    return TripFilter(
      search: search ?? this.search,
      status: clearStatus ? null : (status ?? this.status),
      vehicleId: clearVehicle ? null : (vehicleId ?? this.vehicleId),
      driverId: clearDriver ? null : (driverId ?? this.driverId),
      datePrefix: datePrefix ?? this.datePrefix,
    );
  }
}

class TripFilterNotifier extends Notifier<TripFilter> {
  @override
  TripFilter build() => const TripFilter();

  void setSearch(String value) => state = state.copyWith(search: value);

  void setStatus(TripStatus? status) =>
      state = state.copyWith(status: status, clearStatus: status == null);

  void setVehicleId(int? vehicleId) => state = state.copyWith(
    vehicleId: vehicleId,
    clearVehicle: vehicleId == null,
  );

  void setDriverId(int? driverId) =>
      state = state.copyWith(driverId: driverId, clearDriver: driverId == null);

  void setDatePrefix(String value) => state = state.copyWith(datePrefix: value);

  void clearAll() => state = const TripFilter();
}

final tripFilterProvider = NotifierProvider<TripFilterNotifier, TripFilter>(
  TripFilterNotifier.new,
);

final tripsListProvider = FutureProvider.autoDispose<List<Trip>>((ref) {
  final repo = ref.watch(tripRepositoryProvider);
  final filter = ref.watch(tripFilterProvider);
  final user = ref.watch(authControllerProvider).value;
  final restrictToUserId = user?.role == UserRole.driver ? user?.id : null;

  return repo.fetchTrips(
    search: filter.search,
    status: filter.status,
    vehicleId: filter.vehicleId,
    driverId: filter.driverId,
    datePrefix: filter.datePrefix,
    restrictToUserId: restrictToUserId,
  );
});

final tripDetailProvider = FutureProvider.autoDispose.family<Trip?, int>((
  ref,
  id,
) {
  final user = ref.watch(authControllerProvider).value;
  final restrictToUserId = user?.role == UserRole.driver ? user?.id : null;
  return ref
      .watch(tripRepositoryProvider)
      .getTripById(id, restrictToUserId: restrictToUserId);
});

final assignableVehiclesProvider = FutureProvider.autoDispose
    .family<List<Vehicle>, int?>((ref, currentTripId) {
      return ref
          .watch(tripRepositoryProvider)
          .fetchAssignableVehicles(currentTripId: currentTripId);
    });

final assignableDriversProvider = FutureProvider.autoDispose
    .family<List<Driver>, int?>((ref, currentTripId) {
      return ref
          .watch(tripRepositoryProvider)
          .fetchAssignableDrivers(currentTripId: currentTripId);
    });

final tripOptionsProvider = FutureProvider.autoDispose<List<Trip>>((ref) {
  final user = ref.watch(authControllerProvider).value;
  final restrictToUserId = user?.role == UserRole.driver ? user?.id : null;
  return ref
      .watch(tripRepositoryProvider)
      .fetchTrips(restrictToUserId: restrictToUserId);
});

void invalidateTripData(WidgetRef ref, [int? tripId]) {
  ref.invalidate(tripsListProvider);
  ref.invalidate(tripOptionsProvider);
  ref.invalidate(dashboardSummaryProvider);
  ref.invalidate(vehiclesListProvider);
  ref.invalidate(driversListProvider);
  if (tripId != null) {
    ref.invalidate(tripDetailProvider(tripId));
  }
}
