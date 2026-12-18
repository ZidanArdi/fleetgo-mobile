import 'fuel_transaction.dart';

abstract class FuelRepository {
  Future<List<FuelTransaction>> fetchTransactions({
    String? search,
    int? vehicleId,
    String? fuelType,
    String? datePrefix,
  });

  Future<FuelSummary> fetchSummary({
    String? search,
    int? vehicleId,
    String? fuelType,
    String? datePrefix,
  });

  Future<FuelTransaction?> getTransactionById(int id);

  Future<FuelTransaction> createTransaction(FuelTransactionInput input);

  Future<FuelTransaction> updateTransaction(int id, FuelTransactionInput input);

  Future<void> deleteTransaction(int id);
}
