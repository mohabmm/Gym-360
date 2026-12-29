import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A form longer than a small phone: a box left empty may be above or below what is on screen.
Future<GlobalKey<FormState>> _longForm(WidgetTester tester, {required int emptyBox}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final form = GlobalKey<FormState>();
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Form(
        key: form,
        child: SingleChildScrollView(
          child: Column(children: [
            for (var i = 0; i < 12; i++)
              TextFormField(
                initialValue: i == emptyBox ? '' : 'x',
                decoration: const InputDecoration(helperText: 'help'),
                validator: (text) => text!.isEmpty ? 'write it' : null,
              ),
          ]),
        ),
      ),
    ),
  ));
  return form;
}

void main() {
  testWidgets('a save refused for an empty box below the edge brings the box and its line into view', (tester) async {
    final form = await _longForm(tester, emptyBox: 11);
    expect(form.currentState!.validateInView(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('write it').hitTestable(), findsOneWidget);
  });

  testWidgets('one above the edge too', (tester) async {
    final form = await _longForm(tester, emptyBox: 0);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -2000));
    expect(form.currentState!.validateInView(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('write it').hitTestable(), findsOneWidget);
  });

  testWidgets('nothing moves when all is filled in', (tester) async {
    final form = await _longForm(tester, emptyBox: -1);
    expect(form.currentState!.validateInView(), isTrue);
  });
}
