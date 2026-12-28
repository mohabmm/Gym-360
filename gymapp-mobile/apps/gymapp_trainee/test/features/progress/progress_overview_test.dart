import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/progress_overview.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';

import '../../features/home/journey_fixtures.dart';
import '../../phone/member_fixtures.dart';
import '../../phone/phone_harness.dart';
import '../../phone/session_fixtures.dart';

/// One time an exercise was done: a weight in kilos, or a hold in seconds.
Map<String, dynamic> _kg(int day, num? weight) => {'date': '2026-11-0$day', 'sessionNumber': day, 'sets': 3, 'reps': '10', 'weight': weight};
Map<String, dynamic> _hold(int day, int seconds) => {
      'date': '2026-11-0$day',
      'sessionNumber': day,
      'sets': 1,
      'reps': '1',
      'measure': 'time',
      'setEntries': [
        {'seconds': seconds},
      ],
      'bestSeconds': seconds,
    };

ExerciseProgressModel _board(Map<String, List<Map<String, dynamic>>> exercises) => ExerciseProgressModel.fromJson({
      'summary': {'sessionsLogged': 3, 'hasPaidPackage': true, 'firstSessionDate': '2026-11-01'},
      'exercises': [
        for (final MapEntry(key: name, value: entries) in exercises.entries) {'key': name, 'name': name, 'entries': entries},
      ],
      'sessions': const [],
    });

List<Override> _member(ExerciseProgressModel board, {List<BodyMetricEntryModel> weighIns = const []}) => [
      ...ptMember(runningPackage),
      myExerciseProgressProvider.overrideWith((ref) async => board),
      progressJourneyProvider
          .overrideWith((ref) async => ProgressJourney.from(ProgressJourneyModel(userId: 'm1', entries: weighIns))),
    ];

/// Shows the overview on a tall screen, so every card is built.
Future<void> _show(WidgetTester tester, List<Override> overrides, {Locale locale = const Locale('en')}) =>
    PhoneScene(const Scaffold(body: ProgressOverview()), overrides: overrides, locale: locale, textScale: 1)
        .show(tester, const Phone('tall', Size(400, 3000)));

Finder _in(String card, Finder what) => find.descendant(of: find.byKey(Key(card)), matching: what);

void main() {
  group('the biggest win', _gainTests);
  group('top lifts', _liftTests);
  group('milestones', _milestoneTests);
  group('body since day one', _bodyTests);
  group('pulling down', _refreshTests);
}

void _gainTests() {
  test('is the exercise whose weight went up most since its first time', () {
    final gain = biggestGain(_board({
      'Bench': [_kg(1, 60), _kg(2, 80), _kg(3, 65)],
      'Squat': [_kg(1, 80), _kg(3, 95)],
      'Row': [_kg(1, 50), _kg(3, 40)],
    }));

    expect((gain?.exercise.name, gain?.kg, gain?.sessions), ('Squat', 15.0, 2));
  });

  test('is never claimed when nothing went up, or an exercise was done once', () {
    expect(biggestGain(_board({'Bench': [_kg(1, 60), _kg(3, 60)], 'Row': [_kg(1, 50), _kg(3, 40)]})), isNull);
    expect(biggestGain(_board({'Squat': [_kg(1, 100)]})), isNull);
  });

  test('ignores holds and the times the coach wrote no weight', () {
    final gain = biggestGain(_board({
      'Plank': [_hold(1, 30), _hold(3, 90)],
      'Push-up': [_kg(1, 0), _kg(2, 10), _kg(3, 15)],
    }));

    expect((gain?.exercise.name, gain?.kg), ('Push-up', 5.0));
  });
}

void _liftTests() {
  final cases = <String, (List<Map<String, dynamic>>, List<String>)>{
    'heavier than the first time': ([_kg(1, 60), _kg(3, 62.5)], ['62.5 kg', '▲ 2.5 kg']),
    'lighter than the first time': ([_kg(1, 60), _kg(3, 50)], ['50 kg', '▼ 10 kg']),
    'the same as the first time': ([_kg(1, 60), _kg(3, 60)], ['60 kg', 'Same']),
    'done once': ([_kg(1, 60)], ['60 kg', 'First time']),
    // The coach wrote no weight the last time: that is no number, not a loss of all of it.
    'the last time with no weight written': ([_kg(1, 60), _kg(2, 65), _kg(3, null)], ['65 kg', '▲ 5 kg']),
    'held for longer': ([_hold(1, 30), _hold(3, 45)], ['45 s', '▲ 15 s']),
  };
  for (final MapEntry(key: what, value: (entries, texts)) in cases.entries) {
    testWidgets('an exercise $what reads ${texts.join(' and ')}', (tester) async {
      await _show(tester, _member(_board({'Bench': entries})));

      for (final text in texts) {
        expect(_in('overview_top_lifts', find.text(text)), findsOneWidget, reason: text);
      }
    });
  }

  testWidgets('are the four done most, each with its own number', (tester) async {
    await _show(
      tester,
      _member(_board({
        'Once': [_kg(1, 11)],
        'Bench': [_kg(1, 60), _kg(2, 61), _kg(3, 62)],
        'Squat': [_kg(1, 80), _kg(2, 90), _kg(3, 100)],
        'Row': [_kg(1, 40), _kg(2, 44)],
        'Press': [_kg(1, 30), _kg(2, 33)],
      })),
    );

    for (final text in ['Bench', '62 kg', 'Squat', '100 kg', 'Row', '44 kg', 'Press', '33 kg']) {
      expect(_in('overview_top_lifts', find.text(text)), findsOneWidget, reason: text);
    }
    expect(_in('overview_top_lifts', find.text('Once')), findsNothing);
  });
}

/// The icon above the milestone called [label].
IconData? _stepIcon(WidgetTester tester, String label) {
  final column = find.ancestor(of: _in('overview_milestones', find.text(label)), matching: find.byType(Column)).first;
  return tester.widget<Icon>(find.descendant(of: column, matching: find.byType(Icon))).icon;
}

void _milestoneTests() {
  // Steps are 1, 5, 10, 25, 50, 100 and 200 sessions.
  for (final (done, reached, next, locked) in const [
    (3, '1 session', '5 sessions', '10 sessions'),
    (5, '5 sessions', '10 sessions', '25 sessions'),
    (12, '10 sessions', '25 sessions', '50 sessions'),
  ]) {
    testWidgets('after $done sessions, $reached is ticked, $next is next and $locked is still locked', (tester) async {
      await _show(tester, _attended(done));

      expect(_stepIcon(tester, reached), Icons.check);
      expect(_stepIcon(tester, next), Icons.flag);
      expect(_stepIcon(tester, locked), Icons.lock_outline);
    });
  }

  testWidgets('after the last milestone everything shown is ticked', (tester) async {
    await _show(tester, _attended(200));

    expect(_stepIcon(tester, '200 sessions'), Icons.check);
    expect(_in('overview_milestones', find.byIcon(Icons.flag)), findsNothing);
  });
}

/// A member whose coach logged [count] sessions as done.
List<Override> _attended(int count) => [
      ..._member(_board(const {})),
      mySessionsAllProvider.overrideWith(
          (ref) async => [for (var i = 0; i < count; i++) loggedSession('h$i', DateTime(2026, 1, 1).add(Duration(days: i)))]),
    ];

void _bodyTests() {
  testWidgets('shows the first weight, the latest and the change with its sign', (tester) async {
    final weighIns = [weighIn('2026-11-01', 90), weighIn('2026-11-20', 92.5)];
    await _show(tester, _member(_board(const {}), weighIns: weighIns));

    expect(_in('overview_body', find.text('92.5 kg')), findsOneWidget);
    expect(_in('overview_body', find.textContaining('90 →')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('overview_change_weight'))).data, '+2.5');
  });

  for (final (who, source, says) in [('the coach', 'TrainerMeasured', 1), ('the member', 'SelfReported', 0)]) {
    testWidgets('when $who took the last number, the numbers are ${says == 1 ? '' : 'not '}called the coach\'s', (tester) async {
      final last = BodyMetricEntryModel.fromJson({...weighIn('2026-11-20', 92.5).toJson(), 'source': source});
      await _show(tester, _member(_board(const {}), weighIns: [weighIn('2026-11-01', 90), last]));

      expect(_in('overview_body', find.text('Measured by your coach')), findsExactly(says));
    });
  }

  testWidgets('says nothing when nothing changed', (tester) async {
    await _show(tester, _member(_board(const {}), weighIns: [weighIn('2026-11-01', 90), weighIn('2026-11-20', 90)]));

    expect(find.byKey(const Key('overview_body')), findsNothing);
  });
}

void _refreshTests() {
  testWidgets('asks again for the sessions and the weigh-ins, not only the exercises', (tester) async {
    final asked = <String>[];
    await _show(tester, [
      ..._member(_board(const {})),
      mySessionsAllProvider.overrideWith((ref) async {
        asked.add('sessions');
        return const [];
      }),
      progressJourneyProvider.overrideWith((ref) async {
        asked.add('weigh-ins');
        return ProgressJourney.from(const ProgressJourneyModel(userId: 'm1', entries: []));
      }),
    ]);
    asked.clear();

    await tester.drag(find.byType(ListView), const Offset(0, 1500));
    await tester.pumpAndSettle();

    expect(asked, unorderedEquals(['sessions', 'weigh-ins']));
  });

  testWidgets('a reload that fails says so and keeps the numbers', (tester) async {
    var online = true;
    await _show(tester, [
      ..._member(_board(const {})),
      myExerciseProgressProvider.overrideWith((ref) async {
        if (!online) throw const ApiException(message: 'down', statusCode: 503);
        return _board({'Bench': [_kg(1, 60)]});
      }),
    ]);

    online = false;
    await tester.drag(find.byType(ListView), const Offset(0, 1500));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't refresh right now. This is the last loaded data."), findsOneWidget);
    expect(find.text('60 kg'), findsOneWidget);
  });
}
