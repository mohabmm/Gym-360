import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/session_review_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../../helpers/desk_fixtures.dart';
import '../../helpers/held_answers.dart';
import '../../helpers/phone.dart';
import '../../integration/helpers/test_api_client.dart';

const _happenedRoute = '/api/v1/scheduling/sessions/session-1/dispute/reject';
const _reverseRoute = '/api/v1/scheduling/sessions/session-1/reverse';
const _happened = 'الحصة حصلت';
const _reverse = 'رجّع الحصة';

/// The button of the question that decides, for each answer on the card.
const _yes = {_happened: 'أيوه، حصلت', _reverse: 'رجّع الحصة'};
const _routes = {_happened: _happenedRoute, _reverse: _reverseRoute};

/// What a refusing server sends: its error code and its sentence.
typedef _Said = ({String code, String message});

const _Said _crash = (code: 'ERROR', message: 'NullReferenceException at Handler');
const _Said _notDisputed = (code: 'Scheduling.SessionNotDisputed', message: 'Only a session the trainee disputed can be reversed.');

/// The review list on a small phone with large text, in Arabic, against a fake server.
class _ReviewDesk {
  final TestApiClient server = buildTestApiClient();
  int listLoads = 0;

  Future<void> open(WidgetTester tester, {Widget screen = const SessionReviewScreen()}) =>
      pumpOnPhone(tester, screen, overrides: [
        apiClientProvider.overrideWithValue(server.apiClient),
        disputedSessionsProvider.overrideWith((ref) async {
          listLoads++;
          return [disputedSession(reason: 'كنت مسافر اليوم ده')];
        }),
        memberDetailProvider.overrideWith((ref, id) async => shortMember),
        trainersProvider.overrideWith((ref) async => const [longCoach]),
      ]);

  /// The review list opened from a home page that shows how many sessions wait, as the
  /// real home does: the desk can press Back, and the count is a number that must reload.
  Future<void> openFromHome(WidgetTester tester) async {
    await open(tester, screen: const _Home());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// The server answers [action] with [status]; a refusal carries what the server [said].
  void answers(String action, int status, {_Said said = _crash}) {
    final adapter = server.adapter;
    adapter.onPost(
      _routes[action]!,
      respond: (_) => status < 300 ? adapter.noContent() : adapter.error(status, code: said.code, message: said.message),
    );
  }

  /// Taps [action] on the card and confirms; the answer may still be on its way.
  Future<void> confirm(WidgetTester tester, String action) async {
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_yes[action]!).last);
    await tester.pump();
  }

  /// Taps [action] on the card, confirms the short question and waits for the answer.
  Future<void> decide(WidgetTester tester, String action) async {
    await confirm(tester, action);
    await tester.pumpAndSettle();
  }
}

class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(disputedSessionsProvider).valueOrNull?.length;
    return Scaffold(
      body: TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SessionReviewScreen())),
        child: Text(waiting == null ? 'loading' : 'open'),
      ),
    );
  }
}

/// Whether the two answers on the card can be tapped.
List<bool> _answersEnabled(WidgetTester tester) => [
      for (final action in _routes.keys) tester.widget<TextButton>(find.widgetWithText(TextButton, action)).onPressed != null,
    ];

/// The desk could only reverse a disputed session; when the session really happened it had
/// no answer to give and the session stayed on the review list.
void main() {
  // The member is asked why; the desk decided without ever seeing it.
  testWidgets('the desk reads what the member said before it decides', (tester) async {
    await _ReviewDesk().open(tester);

    expect(find.text('«كنت مسافر اليوم ده»'), findsOneWidget);
  });

  _deciding();
  _failures();
  _whileTheAnswerIsOnItsWay();
}

void _deciding() {
  // D-27: "Cancel" and "Confirm" under "Reverse this session?" did not say whose session it was.
  testWidgets('the question names the member and the day, and its buttons say what they do', (tester) async {
    await _ReviewDesk().open(tester);

    await tester.tap(find.text(_reverse));
    await tester.pumpAndSettle();

    final question = find.byType(AlertDialog);
    expect(find.descendant(of: question, matching: find.textContaining('${shortMember.firstName} ${shortMember.lastName}')), findsOneWidget);
    expect(find.descendant(of: question, matching: find.text('رجوع')), findsOneWidget);
    expect(find.descendant(of: question, matching: find.text('رجّع الحصة')), findsOneWidget);
  });

  for (final action in _routes.keys) {
    testWidgets('"$action", then «رجوع»: nothing is sent and the session stays to review', (tester) async {
      final desk = _ReviewDesk()..answers(action, 204);
      await desk.open(tester);

      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      await tester.tap(find.text('رجوع'));
      await tester.pumpAndSettle();

      expect(desk.server.adapter.recorded, isEmpty);
      expect(_answersEnabled(tester), [true, true]);
    });
  }

  testWidgets('"Session happened" asks first, calls the dispute/reject route and reloads the list', (tester) async {
    final desk = _ReviewDesk();
    desk.server.adapter.onPost(_happenedRoute, respond: (_) => desk.server.adapter.rawResponse(204, null));
    await desk.open(tester);

    await tester.tap(find.text(_happened));
    await tester.pumpAndSettle();
    expect(find.text('الحصة حصلت فعلاً؟'), findsOneWidget);
    expect(desk.server.adapter.recorded, isEmpty, reason: 'nothing is sent before the desk confirms');

    await tester.tap(find.text(_yes[_happened]!));
    await tester.pumpAndSettle();

    expect(desk.server.onlyRequest.method, 'POST');
    expect(desk.server.onlyRequest.path, _happenedRoute);
    expect(find.text('تمام، الحصة فضلت محسوبة'), findsOneWidget);
    expect(desk.listLoads, 2, reason: 'the review list is read again after the decision');
  });

  testWidgets('"Reverse" still calls the reverse route', (tester) async {
    final desk = _ReviewDesk()..answers(_reverse, 204);
    await desk.open(tester);

    await desk.decide(tester, _reverse);

    expect(desk.server.onlyRequest.path, _reverseRoute);
    expect(find.text('تمت إعادة الحصة للباقة'), findsOneWidget);
  });
}

/// A refusal: which answer the desk gave, what the server said, the line shown, and how
/// many times the list was read by the end.
typedef _Refusal = ({String action, int status, _Said said, String shown, int listLoads});

const _refusals = <String, _Refusal>{
  '"Session happened" on an older server without the route (404) gets "not available yet"': (
    action: _happened,
    status: 404,
    said: _crash,
    shown: 'الاختيار ده لسه مش متاح. جرّب تاني بعد شوية.',
    listLoads: 1,
  ),
  '"Session happened": a server problem (500) gets a plain line, never the raw error': (
    action: _happened,
    status: 500,
    said: _crash,
    shown: 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.',
    listLoads: 1,
  ),
  // The reverse route is on every server: "not available yet" was the wrong thing to say.
  '"Reverse": a 404 is about the session, not about a route that is missing': (
    action: _reverse,
    status: 404,
    said: _crash,
    shown: 'العنصر المطلوب غير موجود.',
    listLoads: 1,
  ),
  // The desk read "check your data" for this, as if it had typed something wrong.
  'a session someone already reviewed says so and reloads the list': (
    action: _reverse,
    status: 400,
    said: _notDisputed,
    shown: 'الحصة دي اتراجعت خلاص.',
    listLoads: 2,
  ),
};

void _failures() {
  for (final MapEntry(key: name, value: refusal) in _refusals.entries) {
    testWidgets(name, (tester) async {
      final desk = _ReviewDesk()..answers(refusal.action, refusal.status, said: refusal.said);
      await desk.open(tester);

      await desk.decide(tester, refusal.action);

      expect(find.text(refusal.shown), findsOneWidget);
      expect(find.textContaining('NullReferenceException'), findsNothing);
      expect(desk.listLoads, refusal.listLoads);
    });
  }
}

void _whileTheAnswerIsOnItsWay() {
  testWidgets('both answers on the card are off until the server has answered', (tester) async {
    final desk = _ReviewDesk()..answers(_happened, 500);
    final held = holdAnswers(desk.server);
    await desk.open(tester);

    await desk.confirm(tester, _happened);
    expect(_answersEnabled(tester), [false, false], reason: 'the same session cannot be decided twice');

    held.release();
    await tester.pumpAndSettle();
    expect(_answersEnabled(tester), [true, true], reason: 'after a failure the desk can try again');
  });

  // The screen's own ref threw once the screen was gone: the desk read "error" about a
  // session that was already reversed, and the home screen kept the old count.
  testWidgets('Back pressed before the answer: the desk is told it worked and the numbers reload', (tester) async {
    final desk = _ReviewDesk()..answers(_reverse, 204);
    final held = holdAnswers(desk.server);
    await desk.openFromHome(tester);

    await desk.confirm(tester, _reverse);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SessionReviewScreen), findsNothing);
    final loadsBefore = desk.listLoads;

    held.release();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('تمت إعادة الحصة للباقة'), findsOneWidget);
    expect(desk.listLoads, loadsBefore + 1, reason: 'the home screen reads the sessions to review again');
  });
}
