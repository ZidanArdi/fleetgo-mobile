enum UserRole {
  admin('admin', 'Admin'),
  manager('manager', 'Manager'),
  driver('driver', 'Driver');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  static UserRole fromValue(String value) {
    return UserRole.values.firstWhere(
      (r) => r.value == value.toLowerCase(),
      orElse: () => UserRole.driver,
    );
  }
}

enum AppModule {
  dashboard('/dashboard', 'Dashboard'),
  vehicles('/vehicles', 'Vehicles'),
  drivers('/drivers', 'Drivers'),
  trips('/trips', 'Trips'),
  maintenance('/maintenance', 'Maintenance'),
  fuel('/fuel', 'Fuel'),
  expenses('/expenses', 'Expenses'),
  reports('/reports', 'Reports'),
  profile('/profile', 'Profile');

  const AppModule(this.path, this.title);

  final String path;
  final String title;
}

class AppConstants {
  const AppConstants._();

  static const String appName = 'FleetGo';
  static const String appDescription = 'Fleet & Logistics Management System';
  static const String databaseName = 'fleetgo.db';
  static const int databaseVersion = 5;
  static const String sessionUserIdKey = 'fleetgo_session_user_id';
}
