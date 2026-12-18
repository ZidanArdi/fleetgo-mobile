import 'driver.dart';

abstract interface class DriverRepository {
  Future<List<Driver>> fetchDrivers({
    String? search,
    DriverStatus? status,
    bool includeArchived = false,
  });

  Future<Driver?> getDriverById(int id);

  Future<List<DriverUserOption>> fetchLinkableDriverUsers({
    int? currentDriverUserId,
  });

  Future<Driver> createDriver(DriverInput input);

  Future<Driver> updateDriver(int id, DriverInput input);

  Future<void> archiveDriver(int id);

  Future<void> restoreDriver(int id);
}
