import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/app_user.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../constants/app_constants.dart';
import '../theme/app_theme.dart';

IconData iconForModule(AppModule module) {
  switch (module) {
    case AppModule.dashboard:
      return Icons.dashboard_outlined;
    case AppModule.vehicles:
      return Icons.local_shipping_outlined;
    case AppModule.drivers:
      return Icons.badge_outlined;
    case AppModule.trips:
      return Icons.route_outlined;
    case AppModule.maintenance:
      return Icons.build_outlined;
    case AppModule.fuel:
      return Icons.local_gas_station_outlined;
    case AppModule.expenses:
      return Icons.receipt_long_outlined;
    case AppModule.reports:
      return Icons.assessment_outlined;
    case AppModule.profile:
      return Icons.person_outline;
  }
}

class AppShellScaffold extends ConsumerWidget {
  const AppShellScaffold({
    super.key,
    required this.currentModule,
    required this.body,
    this.actions,
  });

  final AppModule currentModule;
  final Widget body;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final allowed = user?.allowedModules ?? const [AppModule.dashboard];
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(
              Icons.local_shipping,
              color: AppColors.emerald,
              size: 22,
            ),
            const SizedBox(width: 10),
            Text(currentModule.title),
          ],
        ),
        actions: [
          ...?actions,
          if (user != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ActionChip(
                backgroundColor: AppColors.navySurface,
                side: BorderSide.none,
                avatar: const Icon(
                  Icons.verified_user,
                  color: AppColors.emerald,
                  size: 16,
                ),
                label: Text(
                  user.role.label,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                onPressed: () => context.go(AppModule.profile.path),
              ),
            ),
        ],
      ),
      drawer: isWide
          ? null
          : _AppNavDrawer(user: user, allowed: allowed, current: currentModule),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: AppColors.surface,
                  selectedIndex: allowed
                      .indexOf(currentModule)
                      .clamp(0, allowed.length - 1),
                  labelType: NavigationRailLabelType.all,
                  selectedIconTheme: const IconThemeData(
                    color: AppColors.emerald,
                  ),
                  selectedLabelTextStyle: const TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                  onDestinationSelected: (index) =>
                      context.go(allowed[index].path),
                  destinations: [
                    for (final module in allowed)
                      NavigationRailDestination(
                        icon: Icon(iconForModule(module)),
                        label: Text(module.title),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1, color: AppColors.border),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}

class _AppNavDrawer extends ConsumerWidget {
  const _AppNavDrawer({
    required this.user,
    required this.allowed,
    required this.current,
  });

  final AppUser? user;
  final List<AppModule> allowed;
  final AppModule current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Drawer(
      backgroundColor: AppColors.surface,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              color: AppColors.navy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.local_shipping,
                        color: AppColors.emerald,
                        size: 26,
                      ),
                      SizedBox(width: 10),
                      Text(
                        AppConstants.appName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (user != null) ...[
                    Text(
                      user!.fullName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${user!.role.label} • ${user!.email}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (final module in allowed)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        iconForModule(module),
                        color: module == current
                            ? AppColors.emerald
                            : AppColors.textSecondary,
                      ),
                      title: Text(
                        module.title,
                        style: TextStyle(
                          fontWeight: module == current
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: module == current
                              ? AppColors.navy
                              : AppColors.textPrimary,
                        ),
                      ),
                      selected: module == current,
                      selectedTileColor: AppColors.emeraldLight.withValues(
                        alpha: 0.35,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        context.go(module.path);
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            ListTile(
              leading: const Icon(Icons.logout, color: AppColors.danger),
              title: const Text(
                'Logout',
                style: TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () async {
                Navigator.of(context).pop();
                await ref.read(authControllerProvider.notifier).logout();
              },
            ),
          ],
        ),
      ),
    );
  }
}
