import 'dashboard_summary.dart';

abstract interface class DashboardRepository {
  Future<DashboardSummary> fetchSummary({
    DashboardPeriod period = DashboardPeriod.all,
    int? restrictToDriverUserId,
  });
}
