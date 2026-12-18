import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/sqlite_report_repository.dart';
import '../domain/report_models.dart';
import '../domain/report_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return SqliteReportRepository(appDatabase: ref.watch(appDatabaseProvider));
});

class ReportFilterNotifier extends Notifier<ReportFilter> {
  @override
  ReportFilter build() => const ReportFilter();

  void setType(ReportType type) => state = ReportFilter(type: type);

  void setStartDate(String date) => state = state.copyWith(startDate: date);

  void setEndDate(String date) => state = state.copyWith(endDate: date);

  void setVehicleId(int? vehicleId) => state = state.copyWith(
    vehicleId: vehicleId,
    clearVehicle: vehicleId == null,
  );

  void setDriverId(int? driverId) =>
      state = state.copyWith(driverId: driverId, clearDriver: driverId == null);

  void clearFilters() => state = ReportFilter(type: state.type);
}

final reportFilterProvider =
    NotifierProvider<ReportFilterNotifier, ReportFilter>(
      ReportFilterNotifier.new,
    );

final operationalReportProvider = FutureProvider.autoDispose<OperationalReport>(
  (ref) {
    final repo = ref.watch(reportRepositoryProvider);
    final filter = ref.watch(reportFilterProvider);
    return repo.generateReport(filter);
  },
);
