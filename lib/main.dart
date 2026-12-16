import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/database/database_factory_initializer.dart';
import 'features/auth/presentation/auth_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configure platform-specific SQLite factory before any database access.
  initializeDatabaseFactory();

  // Initialize centralized SQLite service and seed initial data if empty.
  final appDatabase = AppDatabase();
  await appDatabase.initialize();

  // Initialize local session storage before mounting the app.
  final preferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(appDatabase),
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const FleetGoApp(),
    ),
  );
}
