import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'journey_fixtures.dart';

/// Weighed in this morning (13 November) at 80 with a waist of 90, and yesterday at 81.
final _history = journeyOf([
      entry('2026-11-12', {ProgressMetric.weight: 81}),
      entry('2026-11-13', {ProgressMetric.weight: 80, ProgressMetric.waist: 90}),
    ]);

/// The check-in form, opened from a page with a way back; [saved] is what it sends.
Future<void> _open(WidgetTester tester, List<MeasurementSubmission> saved) async {
  tester.view.physicalSize = const Size(1080, 8000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Builder(builder: (context) => TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MeasurementEntryPage(
                title: 'Record',
                isArabic: false,
                journey: _history,
                now: DateTime(2026, 11, 13),
                onSubmit: (s) async {
                  saved.add(s);
                  return null;
                },
              ))),
          child: const Text('open'),
        )),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Finder _field(ProgressMetric m) => find.byKey(ValueKey('metric-${m.name}'));

Future<void> _pickDay(WidgetTester tester, String day) async {
  await tester.tap(find.byKey(const ValueKey('check-in-date')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(day));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('save-measurements')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  testWidgets('picking another day shows that day, and never saves today\'s numbers under it', (tester) async {
    final saved = <MeasurementSubmission>[];
    await _open(tester, saved);

    await _pickDay(tester, '12');
    await tester.enterText(_field(ProgressMetric.bodyFat), '20');
    await _save(tester);

    expect(saved.single.date, DateTime(2026, 11, 12));
    expect(saved.single.reading['weight'], 81);
    expect(saved.single.reading['bodyFatPercentage'], 20);
    expect(saved.single.reading['measurements'], isNull, reason: 'the waist was measured today, not yesterday');
  });

  testWidgets('a day with no check-in starts empty, but what was typed moves with the date', (tester) async {
    final saved = <MeasurementSubmission>[];
    await _open(tester, saved);

    await tester.enterText(_field(ProgressMetric.weight), '82.5');
    await _pickDay(tester, '10');
    await _save(tester);

    expect(saved.single.date, DateTime(2026, 11, 10));
    expect(saved.single.reading['weight'], 82.5);
    expect(saved.single.reading['measurements'], isNull);
  });

  testWidgets('looking at today\'s check-in and going back asks nothing; a changed number does', (tester) async {
    await _open(tester, []);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(_field(ProgressMetric.weight), '');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
