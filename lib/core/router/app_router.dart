import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/app_user.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/drivers/presentation/driver_detail_screen.dart';
import '../../features/drivers/presentation/driver_form_screen.dart';
import '../../features/drivers/presentation/drivers_screen.dart';
import '../../features/expenses/presentation/expense_detail_screen.dart';
import '../../features/expenses/presentation/expense_form_screen.dart';
import '../../features/expenses/presentation/expenses_screen.dart';
import '../../features/fuel/presentation/fuel_detail_screen.dart';
import '../../features/fuel/presentation/fuel_form_screen.dart';
import '../../features/fuel/presentation/fuel_screen.dart';
import '../../features/maintenance/presentation/maintenance_detail_screen.dart';
import '../../features/maintenance/presentation/maintenance_form_screen.dart';
import '../../features/maintenance/presentation/maintenance_screen.dart';
import '../../features/notifications/presentation/reminders_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/trips/presentation/trip_detail_screen.dart';
import '../../features/trips/presentation/trip_form_screen.dart';
import '../../features/trips/presentation/trips_screen.dart';
import '../../features/vehicles/presentation/vehicle_detail_screen.dart';
import '../../features/vehicles/presentation/vehicle_form_screen.dart';
import '../../features/vehicles/presentation/vehicles_screen.dart';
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
          .where((m) => location == m.path || location.startsWith('${m.path}/'))
          .firstOrNull;
      if (matchedModule != null && !user.canAccessModule(matchedModule)) {
        return AppModule.dashboard.path;
      }
      final isTripManageRoute =
          location == '/trips/new' ||
          (location.startsWith('/trips/') && location.endsWith('/edit'));
      if (isTripManageRoute && user.role == UserRole.driver) {
        return AppModule.trips.path;
      }
      final isMasterManageRoute =
          (location == '/vehicles/new' ||
              (location.startsWith('/vehicles/') &&
                  location.endsWith('/edit'))) ||
          (location == '/drivers/new' ||
              (location.startsWith('/drivers/') &&
                  location.endsWith('/edit'))) ||
          (location == '/maintenance/new' ||
              (location.startsWith('/maintenance/') &&
                  location.endsWith('/edit'))) ||
          (location == '/fuel/new' ||
              (location.startsWith('/fuel/') && location.endsWith('/edit'))) ||
          (location == '/expenses/new' ||
              (location.startsWith('/expenses/') &&
                  location.endsWith('/edit')));
      if (isMasterManageRoute &&
          matchedModule != null &&
          !user.canManageModule(matchedModule)) {
        return matchedModule.path;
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
        builder: (_, _) => const VehiclesScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const VehicleFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
              return VehicleDetailScreen(vehicleId: id);
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) {
                  final id =
                      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
                  return VehicleFormScreen(vehicleId: id);
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppModule.drivers.path,
        builder: (_, _) => const DriversScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const DriverFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
              return DriverDetailScreen(driverId: id);
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) {
                  final id =
                      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
                  return DriverFormScreen(driverId: id);
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppModule.trips.path,
        builder: (_, _) => const TripsScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const TripFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
              return TripDetailScreen(tripId: id);
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) {
                  final id =
                      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
                  return TripFormScreen(tripId: id);
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppModule.maintenance.path,
        builder: (_, _) => const MaintenanceScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (_, _) => const MaintenanceFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
              return MaintenanceDetailScreen(recordId: id);
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) {
                  final id =
                      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
                  return MaintenanceFormScreen(recordId: id);
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppModule.fuel.path,
        builder: (_, _) => const FuelScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const FuelFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
              return FuelDetailScreen(transactionId: id);
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) {
                  final id =
                      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
                  return FuelFormScreen(transactionId: id);
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppModule.expenses.path,
        builder: (_, _) => const ExpensesScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const ExpenseFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
              return ExpenseDetailScreen(expenseId: id);
            },
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) {
                  final id =
                      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
                  return ExpenseFormScreen(expenseId: id);
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppModule.reports.path,
        builder: (_, _) => const ReportsScreen(),
      ),
      GoRoute(path: '/reminders', builder: (_, _) => const RemindersScreen()),
    ],
  );
});
