import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  testWidgets('"required" goes away as soon as the person fills the field', (tester) async {
    final form = GlobalKey<FormState>();
    await _show(tester, Form(key: form, child: const AppTextField(validator: _required)));
    form.currentState!.validate();
    await tester.pump();
    expect(find.text('مطلوب'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'أحمد');
    await tester.pump();

    expect(find.text('مطلوب'), findsNothing);
  });

  testWidgets('nothing is called wrong while the person is still typing for the first time', (tester) async {
    await _show(tester, const Form(child: AppTextField(validator: _wholeEmail)));

    await tester.enterText(find.byType(TextFormField), 'a');
    await tester.pump();

    expect(find.text('غير صحيح'), findsNothing);
  });

  testWidgets('the hint of an email field starts at the right in Arabic, where the email will be', (tester) async {
    await _show(tester, const AppTextField(hint: 'بريدك', textDirection: TextDirection.ltr));

    expect(_leftEdgeOf(tester, 'بريدك'), greaterThan(tester.getCenter(find.byType(TextFormField)).dx));
  });
}

/// Where the drawn letters start, not the box they are laid out in.
double _leftEdgeOf(WidgetTester tester, String words) {
  final text = tester.renderObject<RenderParagraph>(find.text(words));
  final letters = text.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: words.length)).first;
  return text.localToGlobal(Offset(letters.left, 0)).dx;
}

String? _required(String? value) => value == null || value.isEmpty ? 'مطلوب' : null;
String? _wholeEmail(String? value) => (value ?? '').contains('@') ? null : 'غير صحيح';

Future<void> _show(WidgetTester tester, Widget child) => tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: child),
    ));
