import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../domain/expense.dart';
import 'expense_category_badge.dart';
import 'expense_providers.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(expenseFilterProvider).search,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    final canManage = user?.canManageModule(AppModule.expenses) ?? false;
    final filter = ref.watch(expenseFilterProvider);
    final expensesAsync = ref.watch(expensesListProvider);
    final summaryAsync = ref.watch(expenseSummaryProvider);

    return AppShellScaffold(
      currentModule: AppModule.expenses,
      actions: [
        if (canManage)
          IconButton(
            tooltip: 'Add Expense',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/expenses/new'),
          ),
      ],
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search description, receipt, plate, or trip...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: filter.search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(expenseFilterProvider.notifier)
                                  .setSearch('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) =>
                      ref.read(expenseFilterProvider.notifier).setSearch(value),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: filter.category == null,
                        onSelected: (_) => ref
                            .read(expenseFilterProvider.notifier)
                            .setCategory(null),
                      ),
                      const SizedBox(width: 8),
                      for (final category in ExpenseCategory.values) ...[
                        FilterChip(
                          label: Text(category.label),
                          selected: filter.category == category,
                          onSelected: (_) => ref
                              .read(expenseFilterProvider.notifier)
                              .setCategory(
                                filter.category == category ? null : category,
                              ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      ActionChip(
                        avatar: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          filter.datePrefix.isEmpty
                              ? 'Date'
                              : filter.datePrefix,
                        ),
                        onPressed: () => _pickDateFilter(filter.datePrefix),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(
                          Icons.local_shipping_outlined,
                          size: 16,
                        ),
                        label: Text(
                          filter.vehicleId != null
                              ? 'Vehicle Filtered'
                              : 'Vehicle',
                        ),
                        onPressed: _showVehicleFilterSheet,
                      ),
                      if (filter.category != null ||
                          filter.datePrefix.isNotEmpty ||
                          filter.vehicleId != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            ref.read(expenseFilterProvider.notifier).clearAll();
                          },
                          child: const Text('Reset'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: expensesAsync.when(
              loading: () =>
                  const AppLoadingView(message: 'Loading expenses...'),
              error: (err, _) => AppErrorView(
                message: err.toString(),
                onRetry: () {
                  ref.invalidate(expensesListProvider);
                  ref.invalidate(expenseSummaryProvider);
                },
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const AppEmptyView(
                    icon: Icons.receipt_long_outlined,
                    title: 'No expenses found',
                    subtitle: 'Record an operational expense or adjust your active filters.',
                  );
                }

                return RefreshIndicator(
                  color: AppColors.emerald,
                  onRefresh: () {
                    ref.invalidate(expenseSummaryProvider);
                    return ref.refresh(expensesListProvider.future);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _ExpenseSummaryBanner(
                          summaryAsync: summaryAsync,
                        );
                      }
                      final expense = items[index - 1];
                      return _ExpenseCard(
                        expense: expense,
                        onTap: () => context.push('/expenses/${expense.id}'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDateFilter(String currentPrefix) async {
    if (currentPrefix.isNotEmpty) {
      ref.read(expenseFilterProvider.notifier).setDatePrefix('');
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      ref
          .read(expenseFilterProvider.notifier)
          .setDatePrefix(AppFormatters.formatDateInput(picked));
    }
  }

  Future<void> _showVehicleFilterSheet() async {
    final vehicles = await ref
        .read(vehicleRepositoryProvider)
        .fetchVehicles(includeArchived: true);
    if (!mounted) return;

    var selectedVehicleId = ref.read(expenseFilterProvider).vehicleId;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Filter by Vehicle',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int?>(
                initialValue: selectedVehicleId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Vehicle'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('All vehicles'),
                  ),
                  for (final v in vehicles)
                    DropdownMenuItem<int?>(
                      value: v.id,
                      child: Text(
                        '${v.plateNumber} • ${v.brand} ${v.model}${v.isArchived ? ' (Archived)' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (val) =>
                    setSheetState(() => selectedVehicleId = val),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  ref
                      .read(expenseFilterProvider.notifier)
                      .setVehicleId(selectedVehicleId);
                  Navigator.of(ctx).pop();
                },
                child: const Text('Apply Filter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpenseSummaryBanner extends StatelessWidget {
  const _ExpenseSummaryBanner({required this.summaryAsync});

  final AsyncValue<ExpenseSummary> summaryAsync;

  @override
  Widget build(BuildContext context) {
    return summaryAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (summary) => Card(
        color: AppColors.navy,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Expenses',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppFormatters.currency(summary.totalAmount),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${summary.expenseCount} entries',
                    style: const TextStyle(
                      color: AppColors.emeraldLight,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (summary.totalsByCategory.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    for (final entry in summary.totalsByCategory.entries)
                      Text(
                        '${entry.key.label}: ${AppFormatters.currency(entry.value)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard({required this.expense, required this.onTap});

  final Expense expense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final linkParts = <String>[
      if (expense.vehiclePlate != null)
        '${expense.vehiclePlate}${expense.vehicleIsArchived ? ' (Archived)' : ''}',
      if (expense.tripCode != null) expense.tripCode!,
    ];

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ExpenseCategoryBadge(category: expense.category),
                  const Spacer(),
                  Text(
                    AppFormatters.shortDate(expense.expenseDate),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                expense.description ?? expense.category.label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              if (linkParts.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  linkParts.join(' • '),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppFormatters.currency(expense.amount),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emerald,
                    ),
                  ),
                  if (expense.receiptRef != null)
                    Text(
                      'Ref: ${expense.receiptRef}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
