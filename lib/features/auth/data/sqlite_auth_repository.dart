import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/password_hasher.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class SqliteAuthRepository implements AuthRepository {
  SqliteAuthRepository({required this.appDatabase, required this.preferences});

  final AppDatabase appDatabase;
  final SharedPreferences preferences;

  @override
  Future<AppUser?> restoreSession() async {
    final userId = preferences.getInt(AppConstants.sessionUserIdKey);
    if (userId == null) return null;

    final db = await appDatabase.database;
    final rows = await db.query(
      'users',
      columns: ['id', 'full_name', 'email', 'role', 'is_active'],
      where: 'id = ? AND is_active = 1 AND deleted_at IS NULL',
      whereArgs: [userId],
      limit: 1,
    );

    if (rows.isEmpty) {
      await preferences.remove(AppConstants.sessionUserIdKey);
      return null;
    }

    return AppUser.fromMap(rows.first);
  }

  @override
  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      throw const AuthException('Email and password are required.');
    }

    final db = await appDatabase.database;
    final rows = await db.query(
      'users',
      columns: [
        'id',
        'full_name',
        'email',
        'password_hash',
        'role',
        'is_active',
      ],
      where: 'LOWER(email) = ? AND deleted_at IS NULL',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    if (rows.isEmpty) {
      throw const AuthException('Invalid email or password.');
    }

    final row = rows.first;
    final isActive = (row['is_active']! as int) == 1;
    if (!isActive) {
      throw const AuthException(
        'Account is inactive. Contact an administrator.',
      );
    }

    final storedHash = row['password_hash']! as String;
    if (!PasswordHasher.verifyPassword(password, storedHash)) {
      throw const AuthException('Invalid email or password.');
    }

    final user = AppUser.fromMap(row);
    await preferences.setInt(AppConstants.sessionUserIdKey, user.id);
    return user;
  }

  @override
  Future<void> logout() async {
    await preferences.remove(AppConstants.sessionUserIdKey);
  }
}
