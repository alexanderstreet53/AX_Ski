// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:glencoe_ski/app/glencoe_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Bottom nav switches tabs', (WidgetTester tester) async {
    await tester.pumpWidget(const GlencoeApp());

    expect(find.text('Resort Map'), findsOneWidget);

    // Bottom nav visually hides labels, so tap by icon.
    await tester.tap(find.byIcon(Icons.cloud_outlined));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Weather'), findsWidgets);

    await tester.tap(find.byIcon(Icons.confirmation_number_outlined));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tickets'), findsWidgets);
  });
}
