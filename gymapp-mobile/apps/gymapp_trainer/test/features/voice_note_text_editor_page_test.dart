import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/voice_note/voice_note_text_editor_page.dart';

/// The coach writes or fixes a voice report's text on its own page, so typing and saving never
/// rebuild the audio player. Saving sends the text and closes the page; a failed save keeps the
/// page and the text; closing without saving sends nothing.
void main() {
  const longArabic =
      'النهارده عملنا 3 في 10 بنش بريس، 3 في 10 لات بول داون، 3 في 20 دمبل بايسبس، وعشر دقايق كارديو. '
      'المرة الجاية نزود الوزن 2.5 كيلو ونركز على الضهر.';

  Future<void> openEditor(WidgetTester tester, Future<void> Function(String) onSave) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => VoiceNoteTextEditorPage.open(context, initialText: '', onSave: onSave),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('typing a long Arabic report and saving sends exactly that text and closes', (tester) async {
    String? sent;
    bool? result;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await VoiceNoteTextEditorPage.open(
              context,
              initialText: 'بنش بريس',
              onSave: (text) async => sent = text,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('voice_note_text_field'));
    expect(tester.widget<TextField>(field).controller!.text, 'بنش بريس');
    await tester.enterText(field, longArabic);
    await tester.pump();
    await tester.tap(find.byKey(const Key('voice_note_save_text')));
    await tester.pumpAndSettle();

    expect(sent, longArabic);
    expect(result, isTrue);
    expect(field, findsNothing);
  });

  testWidgets('a failed save keeps the page and the typed text', (tester) async {
    await openEditor(tester, (_) async => throw Exception('offline'));

    final field = find.byKey(const Key('voice_note_text_field'));
    await tester.enterText(field, longArabic);
    await tester.tap(find.byKey(const Key('voice_note_save_text')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('voice_note_text_error')), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, longArabic);
  });

  testWidgets('closing without saving sends nothing', (tester) async {
    var calls = 0;
    await openEditor(tester, (_) async => calls++);

    await tester.enterText(find.byKey(const Key('voice_note_text_field')), 'مسودة');
    await tester.tap(find.byKey(const Key('voice_note_text_cancel')));
    await tester.pumpAndSettle();

    expect(calls, 0);
    expect(find.byKey(const Key('voice_note_text_field')), findsNothing);
  });
}
