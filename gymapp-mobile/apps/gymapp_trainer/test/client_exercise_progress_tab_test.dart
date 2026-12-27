import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/widgets/client_exercise_progress_tab.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/exercise_progress_providers.dart';

import 'exercise_progress_fixtures.dart';

class _PtFlags implements FeatureFlagService {
  @override
  FeatureFlags get current => FeatureFlags.ptDefaults();
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => current;
  @override
  Future<FeatureFlags> refresh() async => current;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

/// The client's board with logged sessions and library exercises that carry muscle groups.
ExerciseProgressModel _clientBoard() {
  final json = trialBoardJson();
  final exercises = json['exercises'] as List;
  (exercises[0] as Map)['muscleGroups'] = ['Chest', 'Triceps'];
  (exercises[1] as Map)['muscleGroups'] = ['Back'];
  json['sessions'] = [
    for (final (n, date, day, key) in [
      (1, '2026-11-01', 'Push Day', 'bench press'),
      (2, '2026-11-03', 'Pull Day', 'barbell row'),
      (3, '2026-11-08', 'Push Day', 'bench press'),
    ])
      {
        'sessionId': 's$n',
        'sessionNumber': n,
        'date': date,
        'dayLabel': day,
        'exerciseKeys': [key],
        'durationMinutes': 50,
        'coachRecap': n == 3 ? {'feedback': 'Strong pressing', 'effortRating': 4} : null,
      },
  ];
  return ExerciseProgressModel.fromJson(json);
}

SessionModel _completed(String id) => SessionModel(
      id: id,
      gymId: 'g1',
      trainerId: 't1',
      memberId: 'c1',
      scheduledAt: DateTime(2026, 11, 8, 18),
      durationMinutes: 50,
      sessionType: 'PersonalTraining',
      status: 'Completed',
      createdAt: DateTime(2026, 11, 1),
    );

Future<void> _pump(WidgetTester tester, {String locale = 'en', List<SessionModel> sessions = const []}) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(_PtFlags()),
      clientExerciseProgressProvider('c1').overrideWith((ref) async => _clientBoard()),
      clientJourneyProvider('c1').overrideWith((ref) async => ProgressJourney.from(
            const ProgressJourneyModel(userId: 'c1', entries: [], goal: ProgressGoalModel(goal: ProgressGoalType.buildMuscle)),
          )),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: ClientExerciseProgressTab(clientId: 'c1', sessions: sessions, isArabic: locale == 'ar')),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('last session already has exercises: the shortcut says Edit, not Record', (tester) async {
    await _pump(tester, sessions: [_completed('s3')]);

    expect(find.textContaining("Edit last session's exercises"), findsOneWidget);
    expect(find.textContaining("Record last session's exercises"), findsNothing);
  });

  testWidgets('last session has no exercises yet: the shortcut says Record', (tester) async {
    await _pump(tester, locale: 'ar', sessions: [_completed('s9')]);

    expect(find.textContaining('سجّل تمارين آخر حصة'), findsOneWidget);
    expect(find.textContaining('عدّل تمارين آخر حصة'), findsNothing);
  });

  testWidgets('coach sees the client month, coach-worded nudges and no renew card', (tester) async {
    await _pump(tester);

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Muscle balance'), findsOneWidget);
    expect(find.textContaining('your client'), findsWidgets);
    expect(find.textContaining('Ask your coach'), findsNothing);
    expect(find.text('I want to renew'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a session opens its full recap', (tester) async {
    await _pump(tester);

    await tester.tap(find.textContaining('Session 3'));
    await tester.pumpAndSettle();

    expect(find.text('Session details'), findsOneWidget);
    expect(find.text('“Strong pressing”'), findsOneWidget);
    expect(find.text('THIS TIME'), findsNothing); // sets folded until opened
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();
    expect(find.text('THIS TIME'), findsOneWidget);
  });

  testWidgets('Arabic: right-to-left', (tester) async {
    await _pump(tester, locale: 'ar');

    expect(find.text('نوفمبر 2026'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('نوفمبر 2026'))), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
