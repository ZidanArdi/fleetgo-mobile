import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/driver.dart';
import 'driver_providers.dart';
import 'driver_status_badge.dart';

class DriversScreen extends ConsumerStatefulWidget {
  const DriversScreen({super.key});

  @override
  ConsumerState<DriversScreen> createState() => _DriversScreenState();
}

class _DriversScreenState extends ConsumerState<DriversScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(driverFilterProvider).search,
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
    final canManage = user?.canManageModule(AppModule.drivers) ?? false;
    final filter = ref.watch(driverFilterProvider);
    final driversAsync = ref.watch(driversListProvider);

    return AppShellScaffold(
      currentModule: AppModule.drivers,
      actions: [
        if (canManage)
          IconButton(
            tooltip: 'Add Driver',
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: () => context.push('/drivers/new'),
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
                    hintText: 'Search name, phone, or SIM number...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: filter.search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(driverFilterProvider.notifier)
                                  .setSearch('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) =>
                      ref.read(driverFilterProvider.notifier).setSearch(value),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: filter.status == null,
                        onSelected: (_) => ref
                            .read(driverFilterProvider.notifier)
                            .setStatus(null),
                      ),
                      const SizedBox(width: 8),
                      for (final status in DriverStatus.values) ...[
                        FilterChip(
                          label: Text(status.label),
                          selected: filter.status == status,
                          onSelected: (_) => ref
                              .read(driverFilterProvider.notifier)
                              .setStatus(
                                filter.status == status ? null : status,
                              ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      FilterChip(
                        label: const Text('Archived'),
                        selected: filter.includeArchived,
                        onSelected: (selected) => ref
                            .read(driverFilterProvider.notifier)
                            .setIncludeArchived(selected),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: driversAsync.when(
              loading: () =>
                  const AppLoadingView(message: 'Loading drivers...'),
              error: (err, _) => AppErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(driversListProvider),
              ),
              data: (drivers) {
                if (drivers.isEmpty) {
                  return AppEmptyView(
                    icon: Icons.badge_outlined,
                    title: 'No drivers found',
                    subtitle: filter.search.isNotEmpty || filter.status != null
                        ? 'Try adjusting your search or filter criteria.'
                        : 'Add your first driver to manage fleet dispatches.',
                  );
                }

                return RefreshIndicator(
                  color: AppColors.emerald,
                  onRefresh: () async =>
                      ref.refresh(driversListProvider.future),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: drivers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final driver = drivers[index];
                      return _DriverCard(
                        driver: driver,
                        onTap: () => context.push('/drivers/${driver.id}'),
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
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({required this.driver, required this.onTap});

  final Driver driver;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: driver.isArchived
                    ? AppColors.border
                    : AppColors.emeraldLight.withValues(alpha: 0.55),
                child: Icon(
                  Icons.badge_outlined,
                  color: driver.isArchived
                      ? AppColors.textSecondary
                      : AppColors.navy,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            driver.fullName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        DriverStatusBadge(status: driver.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${driver.licenseType} • ${driver.licenseNumber}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${driver.phone} • Exp: ${driver.licenseExpiry}${driver.isArchived ? ' • Archived' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              color: driver.isLicenseExpired
                                  ? AppColors.danger
                                  : driver.isLicenseExpiringSoon
                                  ? AppColors.warning
                                  : AppColors.textSecondary,
                              fontWeight:
                                  driver.isLicenseExpired ||
                                      driver.isLicenseExpiringSoon
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
