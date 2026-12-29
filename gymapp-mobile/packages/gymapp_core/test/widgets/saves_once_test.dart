import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A sheet that saves on a slow connection: the test says when the server answers.
class _Sheet extends StatefulWidget {
  final Future<void> Function() send;

  const _Sheet(this.send);

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with SavesOnce {
  void _save() => saveOnce(() async {
        await widget.send();
        closeSelf('saved');
      });

  @override
  Widget build(BuildContext context) => staysWhileSaving(SizedBox(
        height: 200,
        child: Center(child: FilledButton(onPressed: isSaving ? null : _save, child: Text(isSaving ? 'saving' : 'save'))),
      ));
}

late Completer<void> answer;
late int sent;
Object? result;

Future<void> _openSheet(WidgetTester tester) async {
  answer = Completer();
  sent = 0;
  result = null;
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            result = await showSavingSheet<Object>(
              context,
              (_) => _Sheet(() {
                sent++;
                return answer.future;
              }),
            );
          },
          child: const Text('home'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('home'));
  await tester.pumpAndSettle();
}

Future<void> _answers(WidgetTester tester) async {
  answer.complete();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('two presses in the same instant save once, and close the sheet alone', (tester) async {
    await _openSheet(tester);
    await tester.tap(find.text('save'));
    await tester.tap(find.text('save'));
    await tester.pump();
    await _answers(tester);

    expect(sent, 1);
    expect(find.text('saving'), findsNothing);
    expect(find.text('home'), findsOneWidget, reason: 'the page under the sheet stays');
    expect(result, 'saved');
  });

  testWidgets('back and a touch beside the sheet wait for the answer', (tester) async {
    await _openSheet(tester);
    await tester.tap(find.text('save'));
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.tapAt(const Offset(200, 20));
    await tester.drag(find.text('saving'), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('saving'), findsOneWidget);

    await _answers(tester);
    expect(find.text('home'), findsOneWidget);
    expect(result, 'saved');
  });

  testWidgets('a pull down, on the sheet or on its handle, waits for the answer too', (tester) async {
    await _openSheet(tester);
    await tester.tap(find.text('save'));
    await tester.pump();
    final top = tester.getTopLeft(find.byType(_Sheet));
    await tester.flingFrom(top + const Offset(400, -20), const Offset(0, 300), 2000);
    await tester.pump(const Duration(seconds: 1));
    await tester.flingFrom(top + const Offset(20, 20), const Offset(0, 300), 2000);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('saving'), findsOneWidget);

    await _answers(tester);
    expect(result, 'saved');
  });

  testWidgets('with nothing being saved a pull on the handle closes it', (tester) async {
    await _openSheet(tester);
    await tester.flingFrom(tester.getTopLeft(find.byType(_Sheet)) + const Offset(400, -20), const Offset(0, 300), 2000);
    await tester.pumpAndSettle();
    expect(find.text('save'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });
}
