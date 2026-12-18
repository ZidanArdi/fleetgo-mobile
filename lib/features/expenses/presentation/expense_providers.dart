import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/presentation/dashboard_provider.dart';
import '../data/sqlite_expense_repository.dart';
import '../domain/expense.dart';
import '../domain/expense_repository.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return SqliteExpenseRepository(appDatabase: ref.watch(appDatabaseProvider));
});

class ExpenseFilter {
  const ExpenseFilter({
    this.search = '',
    this.category,
    this.vehicleId,
    this.datePrefix = '',
  });

  final String search;
  final ExpenseCategory? category;
  final int? vehicleId;
  final String datePrefix;

  ExpenseFilter copyWith({
    String? search,
    ExpenseCategory? category,
    bool clearCategory = false,
    int? vehicleId,
    bool clearVehicle = false,
    String? datePrefix,
  }) {
    return ExpenseFilter(
      search: search ?? this.search,
      category: clearCategory ? null : (category ?? this.category),
      vehicleId: clearVehicle ? null : (vehicleId ?? this.vehicleId),
      datePrefix: datePrefix ?? this.datePrefix,
    );
  }
}

class ExpenseFilterNotifier extends Notifier<ExpenseFilter> {
  @override
  ExpenseFilter build() => const ExpenseFilter();

  void setSearch(String value) => state = state.copyWith(search: value);

  void setCategory(ExpenseCategory? category) => state = state.copyWith(
    category: category,
    clearCategory: category == null,
  );

  void setVehicleId(int? vehicleId) => state = state.copyWith(
    vehicleId: vehicleId,
    clearVehicle: vehicleId == null,
  );

  void setDatePrefix(String value) => state = state.copyWith(datePrefix: value);

  void clearAll() => state = const ExpenseFilter();
}

final expenseFilterProvider =
    NotifierProvider<ExpenseFilterNotifier, ExpenseFilter>(
      ExpenseFilterNotifier.new,
    );

final expensesListProvider = FutureProvider.autoDispose<List<Expense>>((ref) {
  final repo = ref.watch(expenseRepositoryProvider);
  final filter = ref.watch(expenseFilterProvider);
  return repo.fetchExpenses(
    search: filter.search,
    category: filter.category,
    vehicleId: filter.vehicleId,
    datePrefix: filter.datePrefix,
  );
});

final expenseSummaryProvider = FutureProvider.autoDispose<ExpenseSummary>((
  ref,
) {
  final repo = ref.watch(expenseRepositoryProvider);
  final filter = ref.watch(expenseFilterProvider);
  return repo.fetchSummary(
    search: filter.search,
    category: filter.category,
    vehicleId: filter.vehicleId,
    datePrefix: filter.datePrefix,
  );
});

final expenseDetailProvider = FutureProvider.autoDispose.family<Expense?, int>((
  ref,
  id,
) {
  return ref.watch(expenseRepositoryProvider).getExpenseById(id);
});

void invalidateExpenseData(WidgetRef ref, [int? expenseId]) {
  ref.invalidate(expensesListProvider);
  ref.invalidate(expenseSummaryProvider);
  ref.invalidate(dashboardSummaryProvider);
  if (expenseId != null) {
    ref.invalidate(expenseDetailProvider(expenseId));
  }
}
