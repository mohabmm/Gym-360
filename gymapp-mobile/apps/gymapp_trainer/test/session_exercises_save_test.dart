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

/// Opens the exercises of session s3 (bench press 3×10 at 62.5 kg is saved for it) from a page.
Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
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
        GoRoute(path: '/exercises', builder: (_, __) => const SessionExercisesScreen(sessionId: 's3', clientId: kClientId)),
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
    expect(find.text('Bench press'), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);
  });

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

  testWidgets('what is already recorded could not load: no empty form that would be saved over it', (tester) async {
    var online = false;
    t = buildTestApiClient();
    t.adapter.onGet(_board, respond: (_) => online ? t.adapter.ok(trialBoardJson()) : t.adapter.error(500));
    await _open(tester);

    expect(_save, findsNothing);
    expect(find.byType(AppErrorWidget), findsOneWidget);

    online = true;
    await _tap(tester, find.descendant(of: find.byType(AppErrorWidget), matching: find.bySubtype<ButtonStyleButton>()));
    expect(find.text('Bench press'), findsOneWidget, reason: 'the recorded exercises, ready to edit');
    expect(_save, findsOneWidget);
  });
}
