import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/voice_note/voice_note_text_editor_page.dart';

/// The coach writes or fixes a voice report's text on its own page, so typing and saving never
/// rebuild the audio player. Saving sends the text and closes the page; a failed save keeps the
/// page and the text; closing without saving sends nothing.
void main() {
  testWidgets('typing a long Arabic report and saving sends exactly that text and closes', _savesAndCloses);
  testWidgets('a failed save keeps the page and the typed text', _failedSaveKeepsText);
  testWidgets('closing without saving asks first, and sends nothing', _closeSendsNothing);
  testWidgets('with nothing changed it just closes', _closesUnchanged);
}

const _longArabic = 'النهارده عملنا 3 في 10 بنش بريس، 3 في 10 لات بول داون، 3 في 20 دمبل بايسبس، وعشر دقايق كارديو. '
    'المرة الجاية نزود الوزن 2.5 كيلو ونركز على الضهر.';

final _field = find.byKey(const Key('voice_note_text_field'));

/// Opens the editor from a button and returns a list that gets the page's result once it closes.
Future<List<bool>> _openEditor(WidgetTester tester, Future<void> Function(String) onSave, {String initial = ''}) async {
  final results = <bool>[];
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async =>
              results.add(await VoiceNoteTextEditorPage.open(context, initialText: initial, onSave: onSave)),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

String _fieldText(WidgetTester tester) => tester.widget<TextField>(_field).controller!.text;

Future<void> _savesAndCloses(WidgetTester tester) async {
  String? sent;
  final results = await _openEditor(tester, (text) async => sent = text, initial: 'بنش بريس');

  expect(_fieldText(tester), 'بنش بريس');
  await tester.enterText(_field, _longArabic);
  await tester.tap(find.byKey(const Key('voice_note_save_text')));
  await tester.pumpAndSettle();

  expect(sent, _longArabic);
  expect(results, [true]);
  expect(_field, findsNothing);
}

Future<void> _failedSaveKeepsText(WidgetTester tester) async {
  await _openEditor(tester, (_) async => throw Exception('offline'));

  await tester.enterText(_field, _longArabic);
  await tester.tap(find.byKey(const Key('voice_note_save_text')));
  await tester.pumpAndSettle();

  expect(find.byKey(const Key('voice_note_text_error')), findsOneWidget);
  expect(_fieldText(tester), _longArabic);
}

Future<void> _closeSendsNothing(WidgetTester tester) async {
  var calls = 0;
  final results = await _openEditor(tester, (_) async => calls++);

  await tester.enterText(_field, 'مسودة');
  await tester.pump();
  await _close(tester);
  await tester.tap(find.text('كمل كتابة'));
  await tester.pumpAndSettle();
  expect(_fieldText(tester), 'مسودة');

  await _close(tester);
  await tester.tap(find.text('اخرج'));
  await tester.pumpAndSettle();

  expect(calls, 0);
  expect(results, [false]);
  expect(_field, findsNothing);
}

Future<void> _close(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('voice_note_text_cancel')));
  await tester.pumpAndSettle();
}

Future<void> _closesUnchanged(WidgetTester tester) async {
  final results = await _openEditor(tester, (_) async {}, initial: 'بنش بريس');
  await _close(tester);
  expect(results, [false]);
  expect(_field, findsNothing);
}
