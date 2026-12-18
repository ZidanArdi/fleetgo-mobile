import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/expense.dart';

class ExpenseCategoryBadge extends StatelessWidget {
  const ExpenseCategoryBadge({super.key, required this.category});

  final ExpenseCategory category;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (category) {
      ExpenseCategory.fuel => (AppColors.emeraldLight, AppColors.emerald),
      ExpenseCategory.maintenance => (
        const Color(0xFFFEF3C7),
        AppColors.warning,
      ),
      ExpenseCategory.toll => (const Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
      ExpenseCategory.parking => (
        const Color(0xFFE0E7FF),
        const Color(0xFF4338CA),
      ),
      ExpenseCategory.tripOperations => (
        const Color(0xFFF3E8FF),
        const Color(0xFF7E22CE),
      ),
      ExpenseCategory.other => (AppColors.border, AppColors.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        category.label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
