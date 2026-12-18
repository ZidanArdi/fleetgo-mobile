import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/maintenance_record.dart';

class MaintenanceStatusBadge extends StatelessWidget {
  const MaintenanceStatusBadge({super.key, required this.status});

  final MaintenanceStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      MaintenanceStatus.scheduled => (
        const Color(0xFFFEF3C7),
        AppColors.warning,
      ),
      MaintenanceStatus.inProgress => (
        const Color(0xFFDBEAFE),
        const Color(0xFF1D4ED8),
      ),
      MaintenanceStatus.completed => (
        AppColors.emeraldLight,
        AppColors.emerald,
      ),
      MaintenanceStatus.cancelled => (
        const Color(0xFFFEE2E2),
        AppColors.danger,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
