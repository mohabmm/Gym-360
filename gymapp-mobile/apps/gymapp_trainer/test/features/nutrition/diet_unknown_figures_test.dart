import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'diet_editor_page.dart';
import 'diet_fixtures.dart';

/// What the coach never wrote is left out: "0 kcal" would read as a figure.
void main() {
  testWidgets('a plan with no target and a meal in the coach\'s own words shows no zeros', (tester) async {
    final typed = {
      ...mealJson('Lunch', 'الغدا: أكل البيت', kcal: 0),
      'foodItems': [
        {'name': 'أكل البيت', 'quantity': 1, 'unit': '', 'calories': 0},
      ],
    };
    await openDietTab(tester, editorServer(plan: planJson({for (final d in week) d: [typed]}, calories: 0, macros: 0)));

    expect(find.textContaining('أكل البيت'), findsWidgets);
    final read = [for (final t in tester.widgetList<RichText>(find.byType(RichText))) t.text.toPlainText()];
    expect(read.where((t) => RegExp(r'(^|\D)0 (سعرة|جم)').hasMatch(t)), isEmpty);
  });
}
