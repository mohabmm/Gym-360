import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/plan/data/my_plan_view.dart';
import 'package:gymapp_trainee/features/plan/data/plan_providers.dart';
import 'package:gymapp_trainee/features/plan/presentation/my_plan_screen.dart';

import '../../integration/helpers/mock_http_adapter.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';
import '../home/journey_fixtures.dart';
import 'plan_fixtures.dart';

/// The plan with its first day done with the coach.
Map<String, dynamic> _firstDayDone() {
  final json = myPlanJson(nextDayKey: 'w1b', lastDoneIndex: 0);
  (json['cursor'] as Map)['doneKeys'] = ['w1a'];
  return json;
}

PlanWorkoutModel _workout(String id, {String source = 'CoachSession', bool isVoided = false, int sets = 6}) => PlanWorkoutModel(
      id: id,
      clientId: id,
      dayKey: 'w1a',
      dayTitle: 'Day $id',
      completedOn: DateTime(2026, 11, 22),
      setsDone: sets,
      source: source,
      isVoided: isVoided,
    );

PlanExerciseTrendModel _lift(String name, List<double> kilos) => PlanExerciseTrendModel(
      identity: name,
      name: name,
      points: [
        for (final (i, kg) in kilos.indexed) PlanWeightPointModel(on: DateTime(2026, 11, 22 + i), weightKg: kg),
      ],
    );

Future<void> _show(WidgetTester tester, {Map<String, dynamic>? plan, PlanProgressModel progress = const PlanProgressModel()}) =>
    PhoneScene(const MyPlanScreen(), locale: const Locale('en'), textScale: 1, overrides: [
      authProvider.overrideWith(SignedInMember.new),
      myPlanProvider.overrideWith((ref) async => MyPlanView.build(MyPlanModel.fromJson(plan ?? myPlanJson()), fromCache: false)),
      myPlanProgressProvider.overrideWith((ref) async => progress),
    ]).show(tester, const Phone('tall', Size(420, 2000)));

Future<void> _openProgress(WidgetTester tester, PlanProgressModel progress) async {
  await _show(tester, progress: progress);
  await tester.tap(find.byType(Tab).last);
  await tester.pumpAndSettle();
}

void main() {
  group('the weeks', _weekTests);
  group('progress on the plan', _progressTests);
  group('with no connection', _offlineTests);
}

void _weekTests() {
  testWidgets('tick the day done, mark the next one, and leave the rest open', (tester) async {
    await _show(tester, plan: _firstDayDone());

    Finder icon(String day, IconData data) =>
        find.descendant(of: find.byKey(Key('plan-day-$day')), matching: find.byIcon(data));
    expect(icon('w1a', Icons.check_circle_rounded), findsOneWidget);
    expect(icon('w1b', Icons.today_rounded), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('plan-day-w1b')), matching: find.text('Next')), findsOneWidget);
    expect(find.text('Next'), findsOneWidget, reason: 'one day only is next');
    expectTexts(['1/2', '0/2']);
  });
}

void _progressTests() {
  testWidgets('a workout with the coach counts no sets where none are kept, and no empty "weights" is promised', (tester) async {
    await _openProgress(tester, PlanProgressModel(history: [_workout('A', sets: 0)]));

    expect(find.textContaining('Day A'), findsOneWidget);
    expect(find.textContaining('0 sets'), findsNothing);
    expect(find.text('Weights'), findsNothing, reason: 'weights from sessions are on "My progress"');
  });

  testWidgets('shows each lift from its first weight to the latest, the best and what went up', (tester) async {
    await _openProgress(tester, PlanProgressModel(exercises: [_lift('Squat', [40, 50, 47.5]), _lift('Row', [30, 30])]));

    expectTexts(['40 → 47.5 kg', 'Best: 50 kg', '30 → 30 kg']);
    Finder up(String lift) => find.descendant(of: find.widgetWithText(ListTile, lift), matching: find.byIcon(Icons.arrow_upward_rounded));
    expect(up('Squat'), findsOneWidget);
    expect(up('Row'), findsNothing, reason: 'the row did not go up');
  });

  testWidgets('with every session taken back by the desk the history says there is none, not nothing at all', (tester) async {
    await _openProgress(tester, PlanProgressModel(history: [_workout('A', isVoided: true)]));

    expect(find.text('No plan workouts done yet'), findsOneWidget);
  });

  testWidgets('lists what was done with the coach, without what the desk took back', (tester) async {
    await _openProgress(tester, PlanProgressModel(history: [_workout('A'), _workout('B', isVoided: true), _workout('C', source: 'App')]));

    expect(find.textContaining('Day A'), findsOneWidget);
    expect(find.textContaining('Day B'), findsNothing);
    expect(find.text('With coach'), findsOneWidget);
  });

  testWidgets('before the first session says no workout is done yet', (tester) async {
    await _openProgress(tester, const PlanProgressModel());

    expectTexts(['No plan workouts done yet']);
  });
}

void _offlineTests() {
  late TestApiClient t;
  late MemoryMyPlanCache saved;

  setUp(() {
    t = buildTestApiClient();
    saved = MemoryMyPlanCache();
  });

  /// Opens the plan as a member whose server answers [respond].
  Future<MyPlanView?> open(dynamic Function(MockHttpAdapter server) respond, {String member = 'm1'}) async {
    final adapter = MockHttpAdapter();
    adapter.onGet(ApiEndpoints.myPlan, respond: (_) => respond(adapter));
    t.apiClient.dio.httpClientAdapter = adapter;
    final container = ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      authProvider.overrideWith(() => _MemberCalled(member)),
      myPlanCacheProvider.overrideWithValue(saved),
    ]);
    addTearDown(container.dispose);
    await container.read(authProvider.future);
    container.listen(myPlanProvider, (_, __) {});
    return container.read(myPlanProvider.future);
  }

  test('the last plan opens, marked as a saved copy', () async {
    expect((await open((s) => s.ok(myPlanJson())))?.fromCache, isFalse);

    final offline = await open((s) => s.error(503));

    expect(offline?.fromCache, isTrue);
    expect(offline?.plan.summary.id, 'plan-1');
  });

  test('another member on the same phone never gets it', () async {
    await open((s) => s.ok(myPlanJson()));

    await expectLater(open((s) => s.error(503), member: 'm2'), throwsA(isA<ApiException>()));
  });

  test('a refusal by the server is not hidden behind the saved copy', () async {
    await open((s) => s.ok(myPlanJson()));

    await expectLater(open((s) => s.error(403, code: 'FORBIDDEN')), throwsA(isA<ApiException>()));
  });

  test('a plan the coach took away is forgotten, also offline', () async {
    await open((s) => s.ok(myPlanJson()));
    expect(await open((s) => s.ok(null)), isNull);

    await expectLater(open((s) => s.error(503)), throwsA(isA<ApiException>()));
  });
}

class _MemberCalled extends AuthNotifier {
  final String id;
  _MemberCalled(this.id);

  @override
  Future<AuthState> build() async =>
      AuthState(status: AuthStatus.authenticated, user: longNamedMember.copyWith(id: id), currentGymId: 'g1');
}
