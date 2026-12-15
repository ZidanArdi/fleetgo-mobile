import '../../../core/constants/app_constants.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.isActive,
  });

  final int id;
  final String fullName;
  final String email;
  final UserRole role;
  final bool isActive;

  factory AppUser.fromMap(Map<String, Object?> map) {
    return AppUser(
      id: map['id']! as int,
      fullName: map['full_name']! as String,
      email: map['email']! as String,
      role: UserRole.fromValue(map['role']! as String),
      isActive: (map['is_active']! as int) == 1,
    );
  }

  List<AppModule> get allowedModules {
    switch (role) {
      case UserRole.admin:
        return AppModule.values;
      case UserRole.manager:
        return const [
          AppModule.dashboard,
          AppModule.vehicles,
          AppModule.drivers,
          AppModule.trips,
          AppModule.reports,
          AppModule.profile,
        ];
      case UserRole.driver:
        return const [AppModule.dashboard, AppModule.trips, AppModule.profile];
    }
  }

  bool canAccessModule(AppModule module) => allowedModules.contains(module);

  bool canManageModule(AppModule module) {
    if (!canAccessModule(module)) return false;
    switch (role) {
      case UserRole.admin:
        return module != AppModule.reports;
      case UserRole.manager:
        return module == AppModule.trips;
      case UserRole.driver:
        return module == AppModule.trips;
    }
  }

  String accessSummaryFor(AppModule module) {
    switch (role) {
      case UserRole.admin:
        return module == AppModule.reports
            ? 'View operational reports'
            : 'Full management access';
      case UserRole.manager:
        if (module == AppModule.trips) {
          return 'Manage trip schedules & operations';
        }
        return 'Read-only monitoring access';
      case UserRole.driver:
        if (module == AppModule.trips) {
          return 'View assigned trips & update status';
        }
        return 'Personal profile access';
    }
  }
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}
