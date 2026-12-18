import 'maintenance_record.dart';

abstract class MaintenanceRepository {
  Future<List<MaintenanceRecord>> fetchRecords({
    String? search,
    MaintenanceStatus? status,
    int? vehicleId,
  });

  Future<MaintenanceSummary> fetchSummary({
    String? search,
    MaintenanceStatus? status,
    int? vehicleId,
  });

  Future<MaintenanceRecord?> getRecordById(int id);

  Future<MaintenanceRecord> createRecord(MaintenanceInput input);

  Future<MaintenanceRecord> updateRecord(int id, MaintenanceInput input);

  Future<MaintenanceRecord> updateStatus(int id, MaintenanceStatus status);

  Future<void> deleteRecord(int id);
}
