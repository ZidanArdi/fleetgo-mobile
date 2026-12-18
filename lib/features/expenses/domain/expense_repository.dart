import 'expense.dart';

abstract class ExpenseRepository {
  Future<List<Expense>> fetchExpenses({
    String? search,
    ExpenseCategory? category,
    int? vehicleId,
    String? datePrefix,
  });

  Future<ExpenseSummary> fetchSummary({
    String? search,
    ExpenseCategory? category,
    int? vehicleId,
    String? datePrefix,
  });

  Future<Expense?> getExpenseById(int id);

  Future<Expense> createExpense(ExpenseInput input);

  Future<Expense> updateExpense(int id, ExpenseInput input);

  Future<void> deleteExpense(int id);
}
