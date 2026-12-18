import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/expense.dart';
import 'expense_category_badge.dart';
import 'expense_providers.dart';

class ExpenseDetailScreen extends ConsumerWidget {
  const ExpenseDetailScreen({super.key, required this.expenseId});

  final int expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final canManage = user?.canManageModule(AppModule.expenses) ?? false;
    final expenseAsync = ref.watch(expenseDetailProvider(expenseId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Details'),
        actions: [
          if (canManage && expenseAsync.value != null)
            IconButton(
              tooltip: 'Edit Expense',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/expenses/$expenseId/edit'),
            ),
        ],
      ),
      body: expenseAsync.when(
        loading: () => const AppLoadingView(message: 'Loading expense...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(expenseDetailProvider(expenseId)),
        ),
        data: (expense) {
          if (expense == null) {
            return const AppEmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'Expense not found',
              subtitle: 'The requested expense record could not be located.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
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
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppFormatters.currency(expense.amount),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      if (expense.description != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          expense.description!,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Allocation & Receipt',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(
                        label: 'Category',
                        value: expense.category.label,
                      ),
                      _DetailRow(
                        label: 'Date',
                        value: AppFormatters.shortDate(expense.expenseDate),
                      ),
                      _DetailRow(
                        label: 'Vehicle',
                        value: expense.vehiclePlate != null
                            ? '${expense.vehiclePlate}${expense.vehicleDisplayName != null ? ' (${expense.vehicleDisplayName})' : ''}${expense.vehicleIsArchived ? ' (Archived)' : ''}'
                            : '-',
                      ),
                      _DetailRow(label: 'Trip', value: expense.tripCode ?? '-'),
                      _DetailRow(
                        label: 'Receipt / Ref',
                        value: expense.receiptRef ?? '-',
                      ),
                      if (expense.description != null)
                        _DetailRow(
                          label: 'Description',
                          value: expense.description!,
                        ),
                    ],
                  ),
                ),
              ),
              if (canManage) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove Expense'),
                  onPressed: () => _confirmDelete(context, ref, expense),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Expense?'),
        content: Text(
          'Remove ${expense.category.label} expense of ${AppFormatters.currency(expense.amount)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(expenseRepositoryProvider).deleteExpense(expense.id);
      invalidateExpenseData(ref, expense.id);
      if (context.mounted) context.pop();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(error.toString()),
          ),
        );
      }
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
