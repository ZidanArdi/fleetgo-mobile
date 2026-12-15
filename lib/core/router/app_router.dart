import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/app_user.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../shared/widgets/module_overview_screen.dart';
import '../constants/app_constants.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen<AsyncValue<AppUser?>>(
    authControllerProvider,
    (_, _) => refreshNotifier.notify(),
  );

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      // Keep splash visible only during initial session restore.
      if (authState.isLoading && !authState.hasValue && !authState.hasError) {
        return location == '/splash' ? null : '/splash';
      }

      final user = authState.value;
      if (user == null) {
        return location == '/login' ? null : '/login';
      }

      if (location == '/splash' || location == '/login') {
        return AppModule.dashboard.path;
      }

      final matchedModule = AppModule.values
          .where((m) => m.path == location)
          .firstOrNull;
      if (matchedModule != null && !user.canAccessModule(matchedModule)) {
        return AppModule.dashboard.path;
      }

      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: AppModule.dashboard.path,
        builder: (_, _) => const DashboardScreen(),
      ),
      GoRoute(
        path: AppModule.profile.path,
        builder: (_, _) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppModule.vehicles.path,
        builder: (_, _) => const ModuleOverviewScreen(
          module: AppModule.vehicles,
          description: 'Centralized offline registry for fleet units, plate numbers, operational status, and odometer tracking.',
          plannedCapabilities: [
            'Vehicle list, search, and status filtering',
            'Add/edit fleet units and odometer updates (Admin)',
            'Read-only fleet monitoring (Manager)',
          ],
        ),
      ),
      GoRoute(
        path: AppModule.drivers.path,
        builder: (_, _) => const ModuleOverviewScreen(
          module: AppModule.drivers,
          description: 'Offline driver directory managing license numbers, expiry dates, and dispatch availability.',
          plannedCapabilities: [
            'Driver roster and license expiry tracking',
            'Driver profile management (Admin)',
            'Driver availability monitoring (Manager)',
          ],
        ),
      ),
      GoRoute(
        path: AppModule.trips.path,
        builder: (_, _) => const ModuleOverviewScreen(
          module: AppModule.trips,
          description: 'Trip scheduling, dispatch assignment, and status lifecycle stored in local SQLite.',
          plannedCapabilities: [
            'Schedule trips and assign vehicles/drivers (Admin & Manager)',
            'View assigned trips and update trip status (Driver)',
            'Trip history and completion timestamps',
          ],
        ),
      ),
      GoRoute(
        path: AppModule.maintenance.path,
        builder: (_, _) => const ModuleOverviewScreen(
          module: AppModule.maintenance,
          description: 'Preventive and corrective maintenance logbook linked to fleet vehicles.',
          plannedCapabilities: [
            'Record scheduled and completed services',
            'Track maintenance costs per vehicle',
            'Local service reminder notifications',
          ],
        ),
      ),
      GoRoute(
        path: AppModule.fuel.path,
        builder: (_, _) => const ModuleOverviewScreen(
          module: AppModule.fuel,
          description: 'Fuel transaction logging for liters, cost, and odometer readings per vehicle or trip.',
          plannedCapabilities: [
            'Log fuel refills with odometer validation',
            'Calculate fuel cost and consumption trends',
          ],
        ),
      ),
      GoRoute(
        path: AppModule.expenses.path,
        builder: (_, _) => const ModuleOverviewScreen(
          module: AppModule.expenses,
          description: 'Operational expense ledger covering tolls, parking, permits, and trip-related costs.',
          plannedCapabilities: [
            'Categorized operational expense entry',
            'Expense linkage to vehicles and trips',
          ],
        ),
      ),
      GoRoute(
        path: AppModule.reports.path,
        builder: (_, _) => const ModuleOverviewScreen(
          module: AppModule.reports,
          description: 'Operational summaries and offline PDF report generation from local SQLite records.',
          plannedCapabilities: [
            'Fleet utilization and cost summary charts',
            'Export and print PDF operational reports',
          ],
        ),
      ),
    ],
  );
});
