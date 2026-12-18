import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/vehicle.dart';

class VehicleStatusBadge extends StatelessWidget {
  const VehicleStatusBadge({super.key, required this.status});

  final VehicleStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      VehicleStatus.available => (AppColors.emeraldLight, AppColors.emerald),
      VehicleStatus.inUse => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      VehicleStatus.maintenance => (const Color(0xFFFEF3C7), AppColors.warning),
      VehicleStatus.inactive => (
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
