import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/sqlite_dashboard_repository.dart';
import '../domain/dashboard_repository.dart';
import '../domain/dashboard_summary.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return SqliteDashboardRepository(appDatabase: ref.watch(appDatabaseProvider));
});

final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((
  ref,
) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.fetchSummary();
});
