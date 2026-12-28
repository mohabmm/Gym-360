import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/error_text.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/register_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_detail_screen.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_roster_screen.dart';
import 'package:gymapp_trainer/features/home/presentation/providers/trainer_dashboard_provider.dart';
import 'package:gymapp_trainer/features/home/presentation/screens/trainer_home_screen.dart';
import 'package:gymapp_trainer/features/plans/data/plan_access.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_flow.dart';

import '../integration/helpers/coach_lists_server.dart';
import '../phone/phone_harness.dart';

const _crashed = ApiException(message: 'NullReferenceException at SessionsHandler', statusCode: 500);
const _loadFailedAr = 'ماقدرناش نحمّل البيانات. جرّب تاني.';

/// My clients and the client page gave `e.toString()` to the full-screen error, so a server
/// crash put its own text ("NullReferenceException at …") in front of the coach.
void _loadFailureTests() {
  test('a page that cannot load says so in plain words, in both languages', () {
    expect(loadFailureText(_crashed, isArabic: true), _loadFailedAr);
    expect(loadFailureText(_crashed, isArabic: false), "Couldn't load this. Try again.");
  });

  test('a coach of a suspended gym is told why the session was not saved', () {
    expect(failureText(const GymSuspendedException(), isArabic: true, ar: 'الحصة ماتسجلتش', en: 'Not saved'),
        'التطبيق مش شغال في الجيم بتاعك دلوقتي. كلّم إدارة الجيم.');
  });

  final pages = <(String, Widget, Override)>[
    ('My clients', const ClientRosterScreen(), clientRosterProvider.overrideWith((ref) async => throw _crashed)),
    (
      'the client page',
      const ClientDetailScreen(clientId: 'c1'),
      clientDetailProvider('c1').overrideWith((ref) async => throw _crashed),
    ),
  ];
  for (final (name, page, failing) in pages) {
    testWidgets('$name never shows the server crash text when it cannot load', (tester) async {
      await pumpOnPhone(tester, page, overrides: [featureFlagServiceProvider.overrideWithValue(PtFlags()), failing]);

      expect(find.text(_loadFailedAr), findsOneWidget);
      expect(find.textContaining('NullReferenceException'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets("Home's schedule never shows the server crash text when it cannot load", (tester) async {
    await pumpOnPhone(tester, const TrainerHomeScreen(), phone: const Phone(size: Size(1000, 2400), textScale: 1), overrides: [
      ...CoachListsServer().lists,
      featureFlagServiceProvider.overrideWithValue(BookingFlags()),
      testModeProvider.overrideWith((ref) => false),
      trainerDashboardProvider.overrideWith((ref) async => throw _crashed),
    ]);

    expect(find.text(_loadFailedAr), findsOneWidget);
    expect(find.textContaining('NullReferenceException'), findsNothing);
  });
}

/// Failures used to reach the coach as `e.toString()` ("ApiException(500): ...") or as an
/// English server line on an Arabic screen, and "Give a plan" did nothing at all when offline.
void main() {
  _loadFailureTests();

  const offline = ApiException(message: 'Failed host lookup: api.gym-365.com', errorCode: ConnectionErrorText.networkCode);
  const refusedEn = ApiException(message: 'The trainer is on leave that day.', statusCode: 400);
  const refusedAr = ApiException(message: 'المدرب في إجازة اليوم ده.', statusCode: 400);
  const crashed = ApiException(message: 'NullReferenceException at SessionsHandler', statusCode: 500);

  String told(Object error, {required bool isArabic}) =>
      failureText(error, isArabic: isArabic, ar: 'ما قدرناش نحجز الحصص. جرّب تاني.', en: 'Could not book the sessions. Try again.');

  final cases = <(String, Object, bool, String)>[
    ('no connection: the shared wording, never the host name', offline, true, ConnectionErrorText.offline(isArabic: true)),
    ('a refusal written in English is not shown on an Arabic screen', refusedEn, true, 'ما قدرناش نحجز الحصص. جرّب تاني.'),
    ('a refusal written in Arabic is shown as the server wrote it', refusedAr, true, 'المدرب في إجازة اليوم ده.'),
    ('an English screen shows the server\'s reason', refusedEn, false, 'The trainer is on leave that day.'),
    ('a server crash never shows its own text', crashed, false, 'Could not book the sessions. Try again.'),
    ('anything that is not an API error gets the plain sentence', StateError('boom'), true, 'ما قدرناش نحجز الحصص. جرّب تاني.'),
  ];

  for (final (name, error, isArabic, expected) in cases) {
    test(name, () => expect(told(error, isArabic: isArabic), expected));
  }

  testWidgets('"Give a plan" says why when it cannot start (offline)', (tester) async {
    await pumpOnPhone(
      tester,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) =>
              TextButton(onPressed: () => startPlanForClient(context, 'c1'), child: const Text('give')),
        ),
      ),
      overrides: [coachPlanAccessProvider('c1').overrideWith((ref) async => throw offline)],
    );

    await tester.tap(find.text('give'));
    await tester.pumpAndSettle();

    expect(find.text(ConnectionErrorText.offline(isArabic: true)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the register page fits a 320 px phone with large text, footer included', (tester) async {
    await pumpOnPhone(tester, const RegisterScreen());

    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('تسجيل الدخول'), 300, scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
  });
}
