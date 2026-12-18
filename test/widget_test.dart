import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:fleetgo/app.dart';
import 'package:fleetgo/core/database/app_database.dart';
import 'package:fleetgo/features/auth/presentation/auth_controller.dart';

void main() {
  sqfliteFfiInit();

  testWidgets(
    'FleetGo login, dashboard SQLite metrics, profile, and logout flow',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final appDb = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );

      await appDb.database;

      addTearDown(() async {
        await appDb.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(appDb),
          ],
          child: const FleetGoApp(),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Sign in to FleetGo'), findsOneWidget);

      await tester.ensureVisible(find.text('Admin'));
      await tester.tap(find.text('Admin'));
      await tester.pump();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
      await tester.tap(find.widgetWithText(FilledButton, 'Login'));
      await tester.pumpAndSettle();

      expect(find.text('Fleet Overview'), findsOneWidget);
      expect(find.text('Total Vehicles'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);

      await tester.tap(find.text('Admin'));
      await tester.pumpAndSettle();

      expect(find.text('Role Permissions'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Logout'), 200);
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(find.text('Sign in to FleetGo'), findsOneWidget);
    },
  );
}
