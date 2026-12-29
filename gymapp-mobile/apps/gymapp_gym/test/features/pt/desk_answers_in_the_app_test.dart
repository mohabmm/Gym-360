import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart';

const _unlocks = ApiEndpoints.planUnlocks;
final _awards = ApiEndpoints.challengeAwards;
const _tryAgain = 'تعذّر الحفظ، حاول مرة أخرى';

/// Something the desk decides with one press on a list: where, how, and what is sent.
class _Answer {
  final String page;
  final String method;
  final String path;
  final Future<void> Function(DeskApp app) press;
  final Map<String, Object?>? body;
  final String? refused;

  const _Answer(this.page, this.method, this.path, this.press, {this.body, this.refused = _tryAgain});
}

final _answers = <String, _Answer>{
  'closing a package request': _Answer(
    RoutePaths.ptInterests,
    'POST',
    ApiEndpoints.packageInterestDismiss('lead-1'),
    (app) async {
      await app.tap(find.byType(PopupMenuButton<String>));
      await app.tapText('إغلاق الطلب');
      await app.tapText('اقفل الطلب');
    },
    refused: 'تعذّر الإغلاق، حاول مرة أخرى',
  ),
  'ticking a reward as handed over': _Answer(
    RoutePaths.ptChallenge,
    'PUT',
    ApiEndpoints.challengeAwardDelivered('award-1'),
    (app) => app.tap(find.byType(Checkbox)),
    body: const {'delivered': true},
  ),
  'opening a month for the coach': _Answer(
    '/members/$kMemberId',
    'PUT',
    _unlocks,
    (app) => app.tap(find.byKey(const ValueKey('unlock-month-$kCoachId'))),
    body: const {'trainerId': kCoachId, 'traineeId': kMemberId, 'unlocked': true, 'length': 'ThirtyDays'},
  ),
};

Json _award({bool delivered = false}) => {
      'awardId': 'award-1',
      'traineeId': kMemberId,
      'traineeName': 'منى علي',
      'trainerName': 'عمر سعيد',
      'count': 12,
      'target': 12,
      'reachedAt': '2026-12-20T10:00:00Z',
      'deliveredAt': delivered ? '2026-12-21T10:00:00Z' : null,
      'rewardTextAr': 'جلسة متابعة',
    };

DeskApp _desk(WidgetTester tester) {
  final app = DeskApp(tester, features: {...everyDeskFeature, FeatureFlagKeys.ptStarterPlan});
  app.server
    ..answersGet(_awards, [_award()])
    ..answersGet(_unlocks, {
      'traineeId': kMemberId,
      'coaches': [
        {'trainerId': kCoachId, 'trainerName': 'عمر سعيد', 'unlocked': false, 'length': 'OneWeek', 'limitedPlan': null},
      ],
    });
  return app;
}

void main() {
  useDeskPhone();
  for (final MapEntry(key: what, value: answer) in _answers.entries) {
    _refused(what, answer);
    _leftBefore(what, answer);
  }
  _rewardTests();
  _coachRequestTests();
  _exerciseTests();
}

void _accept(DeskApp app, _Answer answer) {
  final api = app.server.api.adapter;
  answer.method == 'PUT' ? api.instead(answer.path).put(null) : api.instead(answer.path).post(null);
}

void _refused(String what, _Answer answer) {
  testWidgets('$what, refused: the desk is told, it stays, and can be pressed again', (tester) async {
    final app = _desk(tester);
    await app.open(answer.page);
    await answer.press(app);
    expect(find.text(answer.refused!), findsOneWidget);

    await app.messageGone();
    _accept(app, answer);
    await answer.press(app);
    expect(app.sent(answer.method, answer.path), hasLength(2));
    expect(app.sent(answer.method, answer.path).last, answer.body);
    expect(find.text(answer.refused!), findsNothing);
    await app.close();
  });
}

void _leftBefore(String what, _Answer answer) {
  // The page's own reload threw once the page was gone: the desk read "could not save" about
  // something that was saved.
  testWidgets('$what, and the page left before the answer: nothing says it failed', (tester) async {
    final app = _desk(tester);
    _accept(app, answer);
    await app.open();
    await app.push(answer.page);
    final held = app.hold(answer.method);
    await answer.press(app);
    await app.go(RoutePaths.members);
    held.release();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(answer.refused!), findsNothing);
    await app.close();
  });
}

void _rewardTests() {
  testWidgets('a reward handed over moves to the second tab', (tester) async {
    final app = _desk(tester);
    final api = app.server.api.adapter;
    var delivered = false;
    api.instead(_awards).getWith((request) => api.ok([
          if (request.q('delivered') == '$delivered') _award(delivered: delivered),
        ]));
    api.onPut(ApiEndpoints.challengeAwardDelivered('award-1'), respond: (request) {
      delivered = request.bodyAsMap!['delivered'] as bool;
      return api.noContent();
    });
    await app.open(RoutePaths.ptChallenge);
    expect(find.textContaining('12/12 تمرين · 20 ديسمبر · الكابتن عمر سعيد'), findsOneWidget);
    await app.tap(find.byType(Checkbox));
    expect(find.text('مفيش مكافآت مستنية'), findsOneWidget);

    await app.tapText('اتسلمت');
    expect(find.text('منى علي'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    await app.close();
  });
}

void _coachRequestTests() {
  testWidgets('a refused answer to a coach request says why and keeps the request', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server.answersGet(ApiEndpoints.gymTrainers(kGym), [{...coachJson(app.words), 'status': 'Pending'}]);
    for (final answer in ['approve', 'reject']) {
      app.server.refusesPost('${ApiEndpoints.gymTrainers(kGym)}/$kCoachId/$answer', 403, 'FORBIDDEN');
    }
    await app.open(RoutePaths.pendingTrainers);
    for (final hint in ['قبول', 'رفض']) {
      await app.tap(find.byTooltip(hint));
      expect(find.text('ليس لديك صلاحية لتنفيذ هذا الإجراء.'), findsOneWidget, reason: hint);
      await app.messageGone();
    }
    expect(find.text('عمر سعيد'), findsOneWidget);
    await app.close();
  });

  testWidgets('a coach just accepted is no longer marked as waiting in the coach list', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    final trainers = ApiEndpoints.gymTrainers(kGym);
    app.server
      ..answersGet(trainers, [{...coachJson(app.words), 'status': 'Pending'}])
      ..accepts('$trainers/$kCoachId/approve');
    await app.open(RoutePaths.trainers);
    expect(find.text('لسه ما اتقبلش'), findsOneWidget);
    await app.push(RoutePaths.pendingTrainers);
    app.server.api.adapter.instead(trainers).get([coachJson(app.words)]);
    await app.tap(find.byTooltip('قبول'));
    expect(find.byKey(const ValueKey('registered-coach-contact')), findsOneWidget);
    await app.back();

    expect(app.address, RoutePaths.trainers);
    expect(find.text('عمر سعيد'), findsOneWidget);
    expect(find.text('لسه ما اتقبلش'), findsNothing);
    await app.close();
  });
}

void _exerciseTests() {
  testWidgets('an exercise of the gym is added once, the form empties and the list shows it', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.accepts(ApiEndpoints.exercises);
    app.server.answersGet(ApiEndpoints.customExercises, <Object>[]);
    await app.open(RoutePaths.customExercises);
    expect(find.text('لا توجد تمارين مخصصة'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '  ');
    await app.tapText('إضافة تمرين');
    expect(app.server.writes, isEmpty, reason: 'spaces are not a name');

    await tester.enterText(find.byType(TextField).first, 'سكوات بالكرة');
    app.server.api.adapter.instead(ApiEndpoints.customExercises).get({
      'items': [
        {'id': 'e-9', 'name': 'سكوات بالكرة', 'description': null, 'muscleGroups': ['Legs'], 'equipment': 'None', 'category': 'Strength', 'scope': 'GymSpecific', 'isActive': true},
      ],
    });
    await app.tapText('إضافة تمرين');
    expect(find.descendant(of: find.byType(AppCard), matching: find.text('سكوات بالكرة')), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, isEmpty);
    await app.close();
  });

  testWidgets('the exercise list is searched by name, and a search with no match says so', (tester) async {
    final app = DeskApp(tester);
    Json exercise(String id, String name, String? nameAr) => {
          'id': id, 'name': name, 'nameAr': nameAr, 'muscleGroups': ['Legs'], 'equipment': 'None', 'category': 'Strength', 'scope': 'Global', 'isActive': true,
        };
    app.server.answersGet(ApiEndpoints.exercises, {'items': [exercise('e-1', 'Squat', 'سكوات'), exercise('e-2', 'Plank', null)]});
    await app.open(RoutePaths.exercises);
    expect(find.text('سكوات'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'SQUAT');
    await tester.pumpAndSettle();
    expect(find.text('سكوات'), findsOneWidget);
    expect(find.text('Plank'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('لا توجد تمارين'), findsOneWidget);
    await app.close();
  });
}
