import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/presentation/dashboard_provider.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../data/sqlite_fuel_repository.dart';
import '../domain/fuel_repository.dart';
import '../domain/fuel_transaction.dart';

final fuelRepositoryProvider = Provider<FuelRepository>((ref) {
  return SqliteFuelRepository(appDatabase: ref.watch(appDatabaseProvider));
});

class FuelFilter {
  const FuelFilter({
    this.search = '',
    this.vehicleId,
    this.fuelType = '',
    this.datePrefix = '',
  });

  final String search;
  final int? vehicleId;
  final String fuelType;
  final String datePrefix;

  FuelFilter copyWith({
    String? search,
    int? vehicleId,
    bool clearVehicle = false,
    String? fuelType,
    String? datePrefix,
  }) {
    return FuelFilter(
      search: search ?? this.search,
      vehicleId: clearVehicle ? null : (vehicleId ?? this.vehicleId),
      fuelType: fuelType ?? this.fuelType,
      datePrefix: datePrefix ?? this.datePrefix,
    );
  }
}

class FuelFilterNotifier extends Notifier<FuelFilter> {
  @override
  FuelFilter build() => const FuelFilter();

  void setSearch(String value) => state = state.copyWith(search: value);

  void setVehicleId(int? vehicleId) => state = state.copyWith(
    vehicleId: vehicleId,
    clearVehicle: vehicleId == null,
  );

  void setFuelType(String value) => state = state.copyWith(fuelType: value);

  void setDatePrefix(String value) => state = state.copyWith(datePrefix: value);

  void clearAll() => state = const FuelFilter();
}

final fuelFilterProvider = NotifierProvider<FuelFilterNotifier, FuelFilter>(
  FuelFilterNotifier.new,
);

final fuelTransactionsProvider =
    FutureProvider.autoDispose<List<FuelTransaction>>((ref) {
      final repo = ref.watch(fuelRepositoryProvider);
      final filter = ref.watch(fuelFilterProvider);
      return repo.fetchTransactions(
        search: filter.search,
        vehicleId: filter.vehicleId,
        fuelType: filter.fuelType,
        datePrefix: filter.datePrefix,
      );
    });

final fuelSummaryProvider = FutureProvider.autoDispose<FuelSummary>((ref) {
  final repo = ref.watch(fuelRepositoryProvider);
  final filter = ref.watch(fuelFilterProvider);
  return repo.fetchSummary(
    search: filter.search,
    vehicleId: filter.vehicleId,
    fuelType: filter.fuelType,
    datePrefix: filter.datePrefix,
  );
});

final fuelDetailProvider = FutureProvider.autoDispose
    .family<FuelTransaction?, int>((ref, id) {
      return ref.watch(fuelRepositoryProvider).getTransactionById(id);
    });

void invalidateFuelData(WidgetRef ref, [int? txId]) {
  ref.invalidate(fuelTransactionsProvider);
  ref.invalidate(fuelSummaryProvider);
  ref.invalidate(vehiclesListProvider);
  ref.invalidate(dashboardSummaryProvider);
  if (txId != null) {
    ref.invalidate(fuelDetailProvider(txId));
  }
}
