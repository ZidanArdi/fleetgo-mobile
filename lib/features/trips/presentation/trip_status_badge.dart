import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/trip.dart';

class TripStatusBadge extends StatelessWidget {
  const TripStatusBadge({super.key, required this.status});

  final TripStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      TripStatus.scheduled => (const Color(0xFFFEF3C7), AppColors.warning),
      TripStatus.inProgress => (
        const Color(0xFFDBEAFE),
        const Color(0xFF1D4ED8),
      ),
      TripStatus.completed => (AppColors.emeraldLight, AppColors.emerald),
      TripStatus.cancelled => (const Color(0xFFFEE2E2), AppColors.danger),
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
