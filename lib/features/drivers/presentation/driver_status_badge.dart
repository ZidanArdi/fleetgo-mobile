import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/driver.dart';

class DriverStatusBadge extends StatelessWidget {
  const DriverStatusBadge({super.key, required this.status});

  final DriverStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      DriverStatus.available => (AppColors.emeraldLight, AppColors.emerald),
      DriverStatus.onTrip => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      DriverStatus.offDuty => (const Color(0xFFFEF3C7), AppColors.warning),
      DriverStatus.inactive => (
        const Color(0xFFE2E8F0),
        AppColors.textSecondary,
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
