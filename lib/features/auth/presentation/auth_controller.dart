import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../data/sqlite_auth_repository.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase();
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden at startup.');
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return SqliteAuthRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    preferences: ref.watch(sharedPreferencesProvider),
  );
});

final authControllerProvider = AsyncNotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    final repo = ref.watch(authRepositoryProvider);
    return repo.restoreSession();
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncLoading();
    final repo = ref.read(authRepositoryProvider);
    state = await AsyncValue.guard(
      () => repo.login(email: email, password: password),
    );
  }

  Future<void> logout() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.logout();
    state = const AsyncData(null);
  }

  Future<void> resetDemoData() async {
    final currentUser = state.value;
    if (currentUser?.role != UserRole.admin) {
      throw const AuthException('Only administrators can reset demo data.');
    }

    final appDb = ref.read(appDatabaseProvider);
    await appDb.resetDemoData();

    final db = await appDb.database;
    final rows = await db.query(
      'users',
      columns: ['id', 'full_name', 'email', 'role', 'is_active'],
      where: 'email = ? AND is_active = 1 AND deleted_at IS NULL',
      whereArgs: ['admin@fleetgo.local'],
      limit: 1,
    );
    if (rows.isEmpty) {
      await ref.read(authRepositoryProvider).logout();
      state = const AsyncData(null);
      return;
    }

    final adminUser = AppUser.fromMap(rows.first);
    await ref
        .read(sharedPreferencesProvider)
        .setInt(AppConstants.sessionUserIdKey, adminUser.id);
    state = AsyncData(adminUser);
  }
}
