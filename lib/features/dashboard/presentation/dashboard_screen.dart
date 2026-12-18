import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/dashboard_summary.dart';
import 'dashboard_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final period = ref.watch(dashboardPeriodProvider);
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final isDriver = user?.role == UserRole.driver;

    return AppShellScaffold(
      currentModule: AppModule.dashboard,
      actions: [
        IconButton(
          tooltip: 'Reminders & Alerts',
          icon: const Icon(Icons.notifications_outlined),
          onPressed: () => context.push('/reminders'),
        ),
        IconButton(
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: () => ref.invalidate(dashboardSummaryProvider),
        ),
      ],
      body: summaryAsync.when(
        loading: () =>
            const AppLoadingView(message: 'Loading fleet metrics...'),
        error: (err, _) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.invalidate(dashboardSummaryProvider),
        ),
        data: (summary) => RefreshIndicator(
          color: AppColors.emerald,
          onRefresh: () => ref.refresh(dashboardSummaryProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (user != null)
                Card(
                  color: AppColors.navy,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome, ${user.fullName}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${user.role.label} Workspace • Offline SQLite Storage',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.shield_outlined,
                          color: AppColors.emerald,
                          size: 30,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final item in DashboardPeriod.values) ...[
                      ChoiceChip(
                        label: Text(item.label),
                        selected: period == item,
                        onSelected: (_) => ref
                            .read(dashboardPeriodProvider.notifier)
                            .setPeriod(item),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Fleet Overview',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              _MetricsGrid(summary: summary),
              const SizedBox(height: 18),
              _TripStatusSummaryCard(summary: summary, period: period),
              if (!isDriver) ...[
                const SizedBox(height: 14),
                _CostAndMaintenanceCard(summary: summary, period: period),
              ],
              const SizedBox(height: 22),
              Text(
                'Accessible Modules',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              if (user != null)
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final module in user.allowedModules)
                      if (module != AppModule.dashboard &&
                          module != AppModule.profile)
                        SizedBox(
                          width: 170,
                          child: Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                AppTheme.cardRadius,
                              ),
                              onTap: () => context.go(module.path),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      iconForModule(module),
                                      color: AppColors.emerald,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      module.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      user.accessSummaryFor(module),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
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

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final items = [
      _MetricItem(
        label: 'Total Vehicles',
        value: summary.totalVehicles,
        icon: Icons.local_shipping_outlined,
        accent: AppColors.navy,
      ),
      _MetricItem(
        label: 'Available Vehicles',
        value: summary.availableVehicles,
        icon: Icons.check_circle_outline,
        accent: AppColors.emerald,
      ),
      _MetricItem(
        label: 'In Use Vehicles',
        value: summary.inUseVehicles,
        icon: Icons.directions_car_outlined,
        accent: const Color(0xFF1D4ED8),
      ),
      _MetricItem(
        label: 'In Maintenance',
        value: summary.vehiclesInMaintenance,
        icon: Icons.build_circle_outlined,
        accent: AppColors.warning,
      ),
      _MetricItem(
        label: 'Active Trips',
        value: summary.activeTrips,
        icon: Icons.route_outlined,
        accent: AppColors.emerald,
      ),
      _MetricItem(
        label: 'Total Drivers',
        value: summary.totalDrivers,
        icon: Icons.badge_outlined,
        accent: AppColors.navy,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 720 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.55,
          ),
          itemBuilder: (context, index) => _MetricCard(item: items[index]),
        );
      },
    );
  }
}

class _TripStatusSummaryCard extends StatelessWidget {
  const _TripStatusSummaryCard({required this.summary, required this.period});

  final DashboardSummary summary;
  final DashboardPeriod period;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Trips Breakdown',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  period.label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _StatusPill(
                  label: 'Scheduled',
                  count: summary.scheduledTrips,
                  color: AppColors.warning,
                ),
                _StatusPill(
                  label: 'In Progress',
                  count: summary.activeTrips,
                  color: const Color(0xFF1D4ED8),
                ),
                _StatusPill(
                  label: 'Completed',
                  count: summary.completedTrips,
                  color: AppColors.emerald,
                ),
                _StatusPill(
                  label: 'Cancelled',
                  count: summary.cancelledTrips,
                  color: AppColors.danger,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CostAndMaintenanceCard extends StatelessWidget {
  const _CostAndMaintenanceCard({required this.summary, required this.period});

  final DashboardSummary summary;
  final DashboardPeriod period;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Cost & Maintenance Summary',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  period.label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SummaryRow(
              label: 'Maintenance (${summary.maintenanceCount} records)',
              value: AppFormatters.currency(summary.totalMaintenanceCost),
            ),
            _SummaryRow(
              label: 'Active / Scheduled Maintenance',
              value: '${summary.activeMaintenanceCount} jobs',
            ),
            _SummaryRow(
              label: 'Fuel Refills',
              value: AppFormatters.currency(summary.fuelCost),
            ),
            _SummaryRow(
              label: 'Operational Expenses',
              value: AppFormatters.currency(summary.operationalExpenseCost),
            ),
            const Divider(height: 16, color: AppColors.border),
            _SummaryRow(
              label: 'Total Fleet Spend',
              value: AppFormatters.currency(summary.totalCost),
              highlight: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: highlight ? AppColors.navy : AppColors.textSecondary,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: highlight ? 15 : 13,
              fontWeight: FontWeight.w700,
              color: highlight ? AppColors.emerald : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricItem {
  const _MetricItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color accent;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.item});

  final _MetricItem item;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Icon(item.icon, color: item.accent, size: 20),
              ],
            ),
            Text(
              '${item.value}',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: item.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
