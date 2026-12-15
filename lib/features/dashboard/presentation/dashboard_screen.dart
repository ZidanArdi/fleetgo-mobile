import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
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
    final summaryAsync = ref.watch(dashboardSummaryProvider);

    return AppShellScaffold(
      currentModule: AppModule.dashboard,
      actions: [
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
          onRefresh: () async => ref.refresh(dashboardSummaryProvider.future),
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
              const SizedBox(height: 18),
              Text(
                'Fleet Overview',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              _MetricsGrid(summary: summary),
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
