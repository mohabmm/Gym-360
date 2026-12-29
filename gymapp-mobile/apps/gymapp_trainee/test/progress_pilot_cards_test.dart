import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/success_story_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/progress_pilot_cards.dart';
import 'package:intl/date_symbol_data_local.dart';

class _NoNetwork extends Fake implements ApiClient {
  @override
  Future<List<int>> getBytes(String path, {CancelToken? cancelToken}) async => throw StateError('offline');
}

ExerciseProgressModel _board(List<SessionSummaryModel> sessions) => ExerciseProgressModel(
      summary: const ExerciseProgressSummaryModel(),
      days: const [],
      exercises: const [],
      sessions: sessions,
    );

SessionSummaryModel _session(int n, {String? feedback, String? focus}) => SessionSummaryModel(
      sessionId: 's$n',
      sessionNumber: n,
      date: DateTime(2026, 12, n),
      coachRecap: feedback == null ? null : SessionCoachRecapModel(feedback: feedback, nextSessionFocus: focus),
    );

/// What the member has when a card is shown.
class _Member {
  final ProgressGoalModel? goal;
  final List<SessionPackageModel> packages;
  final List<SuccessStoryModel> stories;
  final String locale;

  const _Member({this.goal, this.packages = const [], this.stories = const [], this.locale = 'en'});
}

Future<void> _pump(WidgetTester tester, Widget child, [_Member member = const _Member()]) async {
  final _Member(:goal, :packages, :stories, :locale) = member;
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(_NoNetwork()),
      myCoachNameProvider.overrideWithValue('Ahmed'),
      activePackagesProvider.overrideWith((ref) async => packages),
      progressJourneyProvider.overrideWith((ref) async => ProgressJourney.from(ProgressJourneyModel(
            userId: 'm1',
            entries: [
              BodyMetricEntryModel(
                id: 'e1',
                userId: 'm1',
                gymId: 'g1',
                date: '2026-12-01',
                weight: 90,
                weightUnit: 'Kg',
                source: 'TrainerMeasured',
                loggedBy: 'c1',
                createdAt: DateTime(2026, 12, 1),
              ),
            ],
            goal: goal,
          ))),
      successStoriesFeedProvider.overrideWith((ref) async => stories),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: ListView(children: [child])),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Each of these is on the screen, once.
void _shows(List<String> texts) {
  for (final text in texts) {
    expect(find.text(text), findsOneWidget, reason: text);
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  group('coach note', _coachNoteTests);
  group('goal roadmap', _roadmapTests);
  group('people like you', _peopleLikeYouTests);
}

void _coachNoteTests() {
  {
    testWidgets("shows the coach's latest written note and next focus", (tester) async {
      await _pump(
        tester,
        LatestCoachNoteCard(
          board: _board([
            _session(1, feedback: 'Great start'),
            _session(2, feedback: 'Squat form is solid', focus: 'Legs'),
            _session(3)
          ]),
        ),
      );
      _shows(['Coach Ahmed', 'After session 2', '«Squat form is solid»', 'Next session: Legs']);
    });

    testWidgets('says the coach is writing until the first note, and hides before any session', (tester) async {
      await _pump(tester, LatestCoachNoteCard(board: _board([_session(1)])));
      expect(find.textContaining('writing the session recap'), findsOneWidget);

      await _pump(tester, LatestCoachNoteCard(board: _board(const [])));
      expect(find.byKey(const Key('coach_note_card')), findsNothing);
    });
  }
}

void _occasionTests() {
  for (final (daysAgo, prompt) in const [(0, false), (1, true)]) {
    testWidgets('$daysAgo days after the occasion: ${prompt ? 'asks for the next one' : 'only wishes them well'}', (tester) async {
      final day = DateTime.now().subtract(Duration(days: daysAgo));
      await _pump(
        tester,
        GoalRoadmapCard(onEditGoal: () {}),
        _Member(
          goal: ProgressGoalModel(goal: ProgressGoalType.loseFat, targetWeight: 82, eventType: GoalEventType.wedding, eventDate: DateTime(day.year, day.month, day.day)),
        ),
      );
      expect(find.byKey(const Key('goal_roadmap_prompt')), prompt ? findsOneWidget : findsNothing);
      expect(find.textContaining('Your day is here'), prompt ? findsNothing : findsOneWidget);
      expect(find.byKey(const Key('roadmap_cta')), findsNothing);
      expect(find.text('Trial'), findsNothing);
    });
  }

  testWidgets('without a date it asks for one', (tester) async {
    await _pump(tester, GoalRoadmapCard(onEditGoal: () {}),
        const _Member(goal: ProgressGoalModel(goal: ProgressGoalType.loseFat, targetWeight: 82)));
    expect(find.byKey(const Key('goal_roadmap_prompt')), findsOneWidget);
    expect(find.text('Set the date'), findsOneWidget);
  });
}

/// An Arabic member with a summer date so many days away.
_Member _readyForSummer({required int days, List<SessionPackageModel> packages = const []}) => _Member(
      goal: ProgressGoalModel(
        goal: ProgressGoalType.loseFat,
        eventType: GoalEventType.summer,
        eventDate: DateTime.now().add(Duration(days: days)),
      ),
      packages: packages,
      locale: 'ar',
    );

void _roadmapWithADateTests() {
  testWidgets("with a date: headline, phases, the coach's range and the packages button", (tester) async {
    final event = DateTime.now().add(const Duration(days: 7 * 12));
    await _pump(
      tester,
      GoalRoadmapCard(onEditGoal: () {}),
      _Member(
        goal: ProgressGoalModel(
          goal: ProgressGoalType.loseFat,
          targetWeight: 82,
          eventType: GoalEventType.wedding,
          eventDate: event,
          eventLabel: "my sister's wedding",
          expectedMinKg: 6,
          expectedMaxKg: 8,
          expectedForGoal: ProgressGoalType.loseFat,
          expectedForDate: event,
        ),
      ),
    );
    _shows([
      "Lose 8 kg before my sister's wedding",
      'Trial',
      'Final shape',
      'An estimate, not a promise.',
      'The other weeks open with a package',
    ]);
    expect(find.textContaining("Your coach's estimate: 6 – 8 kg loss by"), findsOneWidget);
    expect(find.byKey(const Key('roadmap_cta')), findsOneWidget);
  });
  _otherMembersTests();

  testWidgets('a one-week phase keeps room for its name beside the long ones', (tester) async {
    await _pump(
      tester,
      GoalRoadmapCard(onEditGoal: () {}),
      _readyForSummer(days: 84),
    );
    double start(String phase) => tester.getTopRight(find.text(phase)).dx;

    final strip = start('التجربة') - tester.getTopLeft(find.byType(GoalRoadmapCard)).dx;
    expect(start('التجربة') - start('تأسيس'), greaterThan(strip / 8));
  });
}

void _otherMembersTests() {
  // The member weighs 90.
  testWidgets('a member already past the target is not told to lose it again', (tester) async {
    await _pump(
      tester,
      GoalRoadmapCard(onEditGoal: () {}),
      _Member(
        goal: ProgressGoalModel(
          goal: ProgressGoalType.loseFat,
          targetWeight: 95,
          eventType: GoalEventType.wedding,
          eventDate: DateTime.now().add(const Duration(days: 30)),
          eventLabel: 'the wedding',
        ),
      ),
    );
    expect(find.text('Lose weight before the wedding'), findsOneWidget);
  });

  testWidgets('a paying member sees no lock and no packages button; Arabic renders', (tester) async {
    await _pump(
      tester,
      GoalRoadmapCard(onEditGoal: () {}),
      _readyForSummer(days: 70, packages: const [SessionPackageModel(id: 'p1', isTrial: false, status: 'Active')]),
    );
    expect(find.byKey(const Key('roadmap_cta')), findsNothing);
    expect(find.textContaining('تقدير تلقائي بمعدل آمن'), findsOneWidget);
    expect(find.text('التجربة'), findsNothing, reason: 'their trial is behind them');
    expect(tester.takeException(), isNull);
  });
}

void _roadmapTests() {
  _occasionTests();
  _roadmapWithADateTests();
}

void _peopleLikeYouTests() {
  {
    testWidgets('hidden with no approved stories', (tester) async {
      await _pump(tester, const PeopleLikeYouSection());
      expect(find.byKey(const Key('people_like_you')), findsNothing);
    });

    testWidgets('shows the result, the name and the same-coach chip', (tester) async {
      await _pump(
        tester,
        const PeopleLikeYouSection(),
        const _Member(stories: [
          SuccessStoryModel(
            id: 's1',
            status: SuccessStoryStatus.approved,
            goal: ProgressGoalType.loseFat,
            weeks: 12,
            weightChangeKg: -9,
            displayName: 'Mohamed A.',
            isSameCoach: true,
            beforePhotoUrl: 'api/v1/progress/stories/s1/before',
            afterPhotoUrl: 'api/v1/progress/stories/s1/after',
          ),
        ]),
      );
      _shows(['People like you at this gym', '−9 kg in 12 weeks', 'Mohamed A. · Fat loss', 'Same coach']);
    });
  }
}
