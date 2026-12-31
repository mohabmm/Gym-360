import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/record_session_sheet.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/record_session_strings.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/session_recorded_sheet.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/session_time_draft.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/trial_recap_widgets.dart';

import 'phone_harness.dart';

/// Before: on a short phone (640 tall and less) the "Session recorded" sheet cut its buttons off
/// when all three next steps were on, and the "Send plan" sheet went under the keyboard.
SessionRecordedSheet _recorded() => SessionRecordedSheet(
      result: RecordedSession(sessionId: 's1', remaining: 2, alreadyLogged: false, startAt: DateTime(2026, 12, 22, 18, 30)),
      clientName: longClientName,
      strings: const RecordSessionStrings(true),
      draft: SessionTimeDraft(DateTime(2026, 12, 22, 18, 40)),
      next: NextSteps(exercises: () {}, measurements: () {}, voiceNote: () {}),
    );

RecordSessionSheet _record() => RecordSessionSheet(
      clientName: longClientName,
      package: const SessionPackageModel(id: 'p1', memberId: 'm1', totalSessions: 3, remainingSessions: 1, isTrial: true),
      strings: const RecordSessionStrings(true),
      draft: SessionTimeDraft(DateTime(2026, 12, 22, 18, 30))..setDay(DateTime(2026, 12, 20)),
      onSubmit: (_) async => throw UnimplementedError(),
    );

Future<void> _open(WidgetTester tester, Widget sheet, Phone phone) async {
  await pumpOnPhone(tester, SheetOpener(sheet: sheet), phone: phone, overrides: [
    isFeatureEnabledProvider.overrideWith((ref, flag) => true),
    sellableSessionCountsProvider.overrideWith((ref) async => const [8, 12, 24]),
  ]);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  for (final phone in const [Phone(), Phone.android]) {
    final where = '${phone.size.width.toInt()}x${phone.size.height.toInt()}';

    testWidgets('"Session recorded" with all three next steps fits and scrolls ($where)', (tester) async {
      await _open(tester, _recorded(), phone);

      expect(tester.takeException(), isNull);
      expect(find.text('متبقي حصتين · سيُطلب من $longClientName تأكيد الحصة.'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const ValueKey('next-voice-note')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the note of a session says the client reads it ($where)', (tester) async {
      await _open(tester, _record(), phone);

      await tester.ensureVisible(find.text('ملاحظة للعميل (اختياري)'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('"Send plan" stays usable above the keyboard ($where)', (tester) async {
      await _open(tester, const SendPlanSheet(packageId: 'p1', clientName: longClientName), phone);
      tester.view.viewInsets = const FakeViewPadding(bottom: 290);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final send = find.widgetWithText(FilledButton, 'إرسال للعميل');
      await tester.ensureVisible(send);
      expect(tester.getBottomLeft(send).dy, lessThanOrEqualTo(phone.size.height - 290));
    });
  }

  testWidgets('"Record session" on a small phone shows the start time alone, on one line', (tester) async {
    await _open(tester, _record(), const Phone());

    expect(tester.takeException(), isNull);
    final start = find.byKey(const ValueKey('start-time'));
    expect(find.descendant(of: start, matching: find.textContaining('وقت البداية')), findsNothing);
    expect(find.byTooltip('وقت البداية'), findsOneWidget);
  });

  testWidgets('"Record session" keeps the words "Start time" where there is room', (tester) async {
    await _open(tester, _record(), Phone.iphone);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('وقت البداية:'), findsOneWidget);
  });

  testWidgets('"Send plan" offers package sizes in correct Arabic', (tester) async {
    await _open(tester, const SendPlanSheet(packageId: 'p1', clientName: 'منى'), Phone.iphone);

    expect(find.text('8 حصص'), findsOneWidget);
    expect(find.text('12 حصة'), findsOneWidget);
  });
}
