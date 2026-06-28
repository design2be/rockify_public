import 'package:rockify/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('onboarding completes and settings opens', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const RockifyApp());

    expect(find.text('Snap a rock'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(find.text('Saved rocks will appear here after a scan.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('OpenAI model'), findsOneWidget);
  });
}
