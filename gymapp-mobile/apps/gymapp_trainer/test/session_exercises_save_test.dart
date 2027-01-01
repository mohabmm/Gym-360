import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_template_picker.dart';

import 'exercise_progress_fixtures.dart';
import 'integration/helpers/recorded_request.dart';
import 'integration/helpers/test_api_client.dart';

/// Saving the exercises of a session: what reaches the server, and what the coach sees after.
late TestApiClient t;

final _logs = ApiEndpoints.sessionExerciseLogs(const SessionId('s3'));
final _board = ApiEndpoints.clientExerciseProgress(kClient);
final _save = find.widgetWithText(FilledButton, 'حفظ التمارين');

/// Opens the exercises of [session] from a page. Bench press 3×10 at 62.5 kg is saved for s3.
Future<void> _open(WidgetTester tester, {String session = 's3', bool watchesNet = false}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      if (watchesNet) netMonitorProvider.overrideWith((ref) => t.monitor),
      sessionLibraryAvailableProvider.overrideWith((ref) => false),
      isFeatureEnabledProvider.overrideWith((ref, flag) => false),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(onPressed: () => context.push('/exercises'), child: const Text('the client')),
          ),
        ),
        GoRoute(path: '/exercises', builder: (_, __) => SessionExercisesScreen(sessionId: session, clientId: kClientId)),
      ]),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('the client'));
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Iterable<RecordedRequest> _saves() => t.adapter.recorded.where((r) => r.method == 'POST');

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter.onGet(_board, respond: (_) => t.adapter.ok(trialBoardJson()));
  });

  testWidgets('saved: the exercises are sent for that session, the coach is told and goes back', (tester) async {
    t.adapter.onPost(_logs, respond: (_) => t.adapter.ok(null));
    await _open(tester);

    await _tap(tester, _save);

    final body = _saves().single;
    expect((body.path, body.bodyAsMap!['dayLabel']), (_logs, 'Push Day'));
    final bench = (body.bodyAsMap!['items'] as List).single as Map;
    expect((bench['exerciseName'], bench['weight'], bench['sets']), ('Bench press', 62.5, 3));
    expect(find.text('تم حفظ التمارين'), findsOneWidget);
    expect(find.text('the client'), findsOneWidget);
  });

  testWidgets('not saved: the coach is told, stays on the page and can press Save again', (tester) async {
    t.adapter.onPost(_logs, respond: (_) => t.adapter.error(500));
    await _open(tester);

    await _tap(tester, _save);

    expect(find.text('تعذر الحفظ، حاول مرة أخرى'), findsOneWidget);
    expect(find.text('ضغط صدر'), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);
  });
  _tappedTwiceTests();
  _noNetTests();

  testWidgets('what is already recorded could not load: no empty form that would be saved over it', (tester) async {
    var online = false;
    t = buildTestApiClient();
    t.adapter.onGet(_board, respond: (_) => online ? t.adapter.ok(trialBoardJson()) : t.adapter.error(500));
    await _open(tester);

    expect(_save, findsNothing);
    expect(find.byType(AppErrorWidget), findsOneWidget);

    online = true;
    await _tap(tester, find.descendant(of: find.byType(AppErrorWidget), matching: find.bySubtype<ButtonStyleButton>()));
    expect(find.text('ضغط صدر'), findsOneWidget, reason: 'the recorded exercises, ready to edit');
    expect(_save, findsOneWidget);
  });

  _writtenByHandTests();
  _leavingTests();
}

/// On the gym floor, on a Wi-Fi whose line is down.
void _noNetTests() {
  testWidgets('not saved for want of a net: the coach is told within seconds, keeps what was written, and one press saves it later',
      (tester) async {
    t.adapter.onPost(_logs, respond: (_) => t.adapter.ok(null));
    await _open(tester, watchesNet: true);
    await t.monitor.watch();
    t.net.internet = false;
    await tester.tap(_save);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('مفيش نت. جرّب تاني لما يرجع. اللي كتبته لسه موجود.'), findsOneWidget);
    expect(find.text('ضغط صدر'), findsOneWidget);
    expect(_saves(), isEmpty);

    t.net.internet = true;
    await tester.pump(NetMonitor.askAgainAfter);
    await tester.pumpAndSettle();
    await _tap(tester, _save);
    expect(_saves(), hasLength(1));
    expect(find.text('the client'), findsOneWidget);
  });

  testWidgets('opened with no net it says it could not, and opens by itself once the net is back', (tester) async {
    t.net.network = false;
    await t.monitor.watch();
    await _open(tester, watchesNet: true);
    expect(find.byType(AppErrorWidget), findsOneWidget);

    t.net.join();
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.text('ضغط صدر'), findsOneWidget);
  });
}

void _tappedTwiceTests() {
  testWidgets('two quick taps on Save send the exercises once', (tester) async {
    t.adapter.onPost(_logs, respond: (_) => t.adapter.ok(null));
    await _open(tester);

    final button = tester.getCenter(_save);
    await tester.tapAt(button);
    await tester.pump();
    await tester.tapAt(button);
    await tester.pumpAndSettle();

    expect(_saves(), hasLength(1));
  });

  testWidgets('two taps in the same instant save every exercise once and leave the client page open', (tester) async {
    t.adapter.onPost(_logs, respond: (_) => t.adapter.ok(null));
    await _open(tester);

    await tester.tap(_save);
    await tester.tap(_save);
    await tester.pumpAndSettle();

    expect(_saves(), hasLength(1));
    expect(find.text('the client'), findsOneWidget);
  });
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextFormField, label).last, text);
  await tester.pump();
}

/// "12×40 (أول مرة)" for each set as it was sent, or "90s×10".
List<String> _sentSets(Map item) => [
      for (final s in (item['setEntries'] as List).cast<Map>())
        '${s['seconds'] == null ? s['reps'] : '${s['seconds']}s'}×${s['weight']}${s['note'] == null ? '' : ' (${s['note']})'}',
    ];

void _writtenByHandTests() {
  testWidgets('what the coach writes by hand arrives as written: day, sets, kilos, notes and the next target', (tester) async {
    final logs = ApiEndpoints.sessionExerciseLogs(const SessionId('s9'));
    t.adapter.onPost(logs, respond: (_) => t.adapter.ok(null));
    await _open(tester, session: 's9');

    await _tap(tester, find.text('أخرى…'));
    await tester.enterText(find.byType(TextField).last, ' أكتاف وذراعين ');
    await _tap(tester, find.text('تم'));
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'أكتاف وذراعين')).selected, isTrue);

    await _type(tester, 'التمرين', 'Squat');
    for (final (n, reps, kg) in [(1, '١٢', '40'), (2, '10', '٤٢٫٥'), (3, '8', '45')]) {
      await _type(tester, 'عدات م$n', reps);
      await _type(tester, 'كجم م$n', kg);
    }
    await _type(tester, 'ملاحظة للعميل على م3', 'بمساعدة');
    await _type(tester, 'ملاحظة للعميل على التمرين', 'ركبته كويسة');
    await _tap(tester, find.text('هدف الحصة القادمة'));
    await _type(tester, 'العدات (مثال 8-12)', '٨-١٠');
    await _type(tester, 'الوزن (كجم)', '50');

    await _tap(tester, find.text('أضف تمرين'));
    await _type(tester, 'التمرين', 'Plank');
    await _tap(tester, find.text('وقت').last);
    await _tap(tester, find.byTooltip('مجموعة أقل').last);
    await _type(tester, 'وقت م1 (ث أو د:ث)', '1:30');
    await _type(tester, 'وقت م2 (ث أو د:ث)', '45');
    await _tap(tester, _save);

    final body = _saves().single.bodyAsMap!;
    final [squat, plank] = (body['items'] as List).cast<Map>();
    expect((body['dayLabel'], squat['exerciseName'], squat['notes']), ('أكتاف وذراعين', 'Squat', 'ركبته كويسة'));
    expect(_sentSets(squat), ['12×40.0', '10×42.5', '8×45.0 (بمساعدة)']);
    expect(squat['target'], {'sets': null, 'reps': '8-10', 'weight': 50.0, 'seconds': null});
    expect((plank['measure'], plank['target']), ('time', null));
    expect(_sentSets(plank), ['90s×null', '45s×null']);
  });

  testWidgets('no name for the day, or changing your mind, leaves the day as it was', (tester) async {
    await _open(tester, session: 's9');
    for (final answer in ['إلغاء', 'تم']) {
      await _tap(tester, find.text('أخرى…'));
      await _tap(tester, find.text(answer));
      expect(tester.takeException(), isNull);
      expect(tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).where((c) => c.selected), isEmpty);
    }
  });
}

void _leavingTests() {
  final back = find.byType(BackButton);

  testWidgets('going back with exercises not saved asks first, and staying keeps them', (tester) async {
    await _open(tester, session: 's9');
    await _type(tester, 'التمرين', 'Squat');

    await _tap(tester, back);
    expect(find.text('التمارين اللي كتبتها لسه ماتحفظتش.'), findsOneWidget);
    await _tap(tester, find.text('كمل كتابة'));
    expect(find.text('Squat'), findsOneWidget);

    await _tap(tester, back);
    await _tap(tester, find.text('اخرج'));
    expect(find.text('the client'), findsOneWidget);
    expect(_saves(), isEmpty);
  });

  testWidgets('removing a saved exercise is a change too', (tester) async {
    await _open(tester);
    await _tap(tester, find.text('أضف تمرين'));
    await _tap(tester, find.byTooltip('حذف').last);
    await _tap(tester, back);
    expect(find.text('التمارين اللي كتبتها لسه ماتحفظتش.'), findsOneWidget);
  });

  testWidgets('looking at what is saved, or at what a day filled in, does not ask', (tester) async {
    await _open(tester);
    await _tap(tester, back);
    expect(find.text('the client'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, session: 's9');
    await _tap(tester, find.text('يوم الدفع'));
    expect(find.text('ضغط صدر'), findsOneWidget);
    await _tap(tester, back);
    expect(find.text('the client'), findsOneWidget);
  });
}
