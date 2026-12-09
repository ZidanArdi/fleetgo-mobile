import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fleetgo/app.dart';

void main() {
  testWidgets('FleetGoApp renders bootstrap screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FleetGoApp()));

    expect(find.text('FleetGo'), findsOneWidget);
    expect(find.text('Fleet & Logistics Management System'), findsOneWidget);
  });
}
