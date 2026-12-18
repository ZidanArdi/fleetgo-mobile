import 'vehicle.dart';

abstract interface class VehicleRepository {
  Future<List<Vehicle>> fetchVehicles({
    String? search,
    VehicleStatus? status,
    bool includeArchived = false,
  });

  Future<Vehicle?> getVehicleById(int id);

  Future<Vehicle> createVehicle(VehicleInput input);

  Future<Vehicle> updateVehicle(int id, VehicleInput input);

  Future<void> archiveVehicle(int id);

  Future<void> restoreVehicle(int id);
}
