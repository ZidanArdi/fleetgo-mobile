import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/sqlite_dashboard_repository.dart';
import '../domain/dashboard_repository.dart';
import '../domain/dashboard_summary.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return SqliteDashboardRepository(appDatabase: ref.watch(appDatabaseProvider));
});

class DashboardPeriodNotifier extends Notifier<DashboardPeriod> {
  @override
  DashboardPeriod build() => DashboardPeriod.all;

  void setPeriod(DashboardPeriod period) => state = period;
}

final dashboardPeriodProvider =
    NotifierProvider<DashboardPeriodNotifier, DashboardPeriod>(
      DashboardPeriodNotifier.new,
    );

final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((
  ref,
) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  final period = ref.watch(dashboardPeriodProvider);
  final user = ref.watch(authControllerProvider).value;
  final restrictDriver = user?.role == UserRole.driver ? user?.id : null;
  return repo.fetchSummary(
    period: period,
    restrictToDriverUserId: restrictDriver,
  );
});
