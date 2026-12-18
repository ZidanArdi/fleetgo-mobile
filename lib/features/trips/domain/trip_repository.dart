import '../../drivers/domain/driver.dart';
import '../../vehicles/domain/vehicle.dart';
import 'trip.dart';

abstract interface class TripRepository {
  Future<List<Trip>> fetchTrips({
    String? search,
    TripStatus? status,
    int? vehicleId,
    int? driverId,
    String? datePrefix,
    int? restrictToUserId,
  });

  Future<Trip?> getTripById(int id, {int? restrictToUserId});

  Future<List<Vehicle>> fetchAssignableVehicles({int? currentTripId});

  Future<List<Driver>> fetchAssignableDrivers({int? currentTripId});

  Future<Trip> createTrip(TripInput input);

  Future<Trip> updateTrip(int id, TripInput input);

  Future<Trip> startTrip(int id, {int? startOdometer});

  Future<Trip> completeTrip(int id, {required int endOdometer});

  Future<Trip> cancelTrip(int id);
}
