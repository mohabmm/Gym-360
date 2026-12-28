import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

Future<void> _showArabic(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: child))),
    );

void main() {
  testWidgets('a left-to-right field on an Arabic screen types left to right from the screen\'s own side', (tester) async {
    await _showArabic(tester, const AppTextField(textDirection: TextDirection.ltr));

    final field = tester.widget<TextField>(find.byType(TextField));
    expect((field.textDirection, field.textAlign), (TextDirection.ltr, TextAlign.right));
  });

  testWidgets('a field with no direction follows the screen', (tester) async {
    await _showArabic(tester, const AppTextField());

    final field = tester.widget<TextField>(find.byType(TextField));
    expect((field.textDirection, field.textAlign), (null, TextAlign.right));
  });

  testWidgets('a section header wraps a long title instead of cutting it', (tester) async {
    await _showArabic(tester, const SectionHeader(title: 'خطط عملائي', subtitle: 'محتاجين متابعة', actionText: 'الكل'));

    final title = tester.widget<Text>(find.text('خطط عملائي'));
    final subtitle = tester.widget<Text>(find.text('محتاجين متابعة'));
    expect((title.maxLines, subtitle.maxLines), (2, 3));
  });

  testWidgets('the header\'s "see all" arrow is the one that flips by itself in Arabic', (tester) async {
    await _showArabic(tester, SectionHeader(title: 'الإعلانات', actionText: 'الكل', onAction: () {}));

    // chevron_right mirrors in right-to-left; swapping it by hand for chevron_left flipped it back.
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
  });
}
