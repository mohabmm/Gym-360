import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/error_text.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/register_screen.dart';
import 'package:gymapp_trainer/features/plans/data/plan_access.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_flow.dart';

import '../phone/phone_harness.dart';

/// Failures used to reach the coach as `e.toString()` ("ApiException(500): ...") or as an
/// English server line on an Arabic screen, and "Give a plan" did nothing at all when offline.
void main() {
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
              TextButton(onPressed: () => startPlanForClient(context, ref, 'c1'), child: const Text('give')),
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
