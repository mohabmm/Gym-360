import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/pt_sessions_screen.dart';

import '../../phone/member_fixtures.dart';
import '../../phone/phone_harness.dart';
import '../../phone/session_fixtures.dart';
import '../home/journey_fixtures.dart';

/// «حصصي» for a member with these packages, over whatever [more] changes.
Future<void> _show(WidgetTester tester, List<SessionPackageModel> packages, {FakeFlags? flags, List<Override> more = const []}) =>
    PhoneScene(const PtSessionsScreen(), textScale: 1, overrides: [
      ...ptMember(runningPackage),
      if (flags != null) featureFlagServiceProvider.overrideWithValue(flags),
      activePackagesProvider.overrideWith((ref) async => packages),
      ...more,
    ]).show(tester, const Phone('tall', Size(400, 2400)));

String _left(WidgetTester tester, String id) => tester.widget<Text>(find.byKey(Key('package_left_$id'))).data!;

final _trial = runningPackage.copyWith(id: 'free', totalSessions: 3, remainingSessions: 1, isTrial: true);

void main() {
  testWidgets('each running package shows its own balance; a finished one is not counted', (tester) async {
    await _show(tester, [runningPackage, lowPackage.copyWith(id: 'p2', totalSessions: 8), finishedPackage]);

    expect(_left(tester, 'p1'), 'باقي 8 من 12 حصة');
    expect(_left(tester, 'p2'), 'باقي 2 من 8 حصص');
    expect(find.byKey(const Key('package_left_old')), findsNothing);
  });

  testWidgets('a package with 3 sessions or fewer asks to renew with its coach; one with 4 does not', (tester) async {
    await _show(tester, [runningPackage.copyWith(remainingSessions: 3)]);
    expect(find.text('جدّد مع Bassem'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _show(tester, [runningPackage.copyWith(remainingSessions: 4)]);
    expect(find.text('جدّد مع Bassem'), findsNothing);
  });

  testWidgets('a free trial is named so and never asked to renew', (tester) async {
    await _show(tester, [_trial]);

    expect(find.text('تجربة مجانية'), findsOneWidget);
    expect(find.text('جدّد مع Bassem'), findsNothing);
  });

  testWidgets('in a gym without renew requests a low package points to the desk', (tester) async {
    await _show(tester, [lowPackage], flags: FakeFlags.without(FeatureFlagKeys.ptPackageInterest));

    expect(find.text('اقتربت باقتك على الانتهاء، جدّدها من الاستقبال.'), findsOneWidget);
    expect(find.text('جدّد مع Bassem'), findsNothing);
  });

  group('the list of sessions', () {
    testWidgets('marks the sessions waiting, disputed or taken back, not the confirmed ones', (tester) async {
      final states = ['Pending', 'Confirmed', 'Disputed', 'Reversed'];
      await _show(tester, [runningPackage], more: [
        mySessionsAllProvider.overrideWith((ref) async =>
            [for (final (i, state) in states.indexed) loggedSession('x$i', DateTime(2026, 11, 1 + i, 18), confirmation: state)]),
      ]);

      for (final (i, label) in ['بانتظار تأكيدك', null, 'قيد المراجعة', 'اترجّعت'].indexed) {
        final card = find.byKey(Key('session_card_x$i'));
        for (final known in ['بانتظار تأكيدك', 'مؤكدة', 'قيد المراجعة', 'اترجّعت']) {
          expect(find.descendant(of: card, matching: find.text(known)), known == label ? findsOneWidget : findsNothing,
              reason: '${states[i]}: $known');
        }
      }
    });

    testWidgets('that could not be loaded offers a retry, never "no sessions yet"', (tester) async {
      await _show(tester, [runningPackage], more: [
        mySessionsAllProvider.overrideWith((ref) async => throw const ApiException(message: 'down', statusCode: 500)),
      ]);

      expect(find.text('ماقدرناش نحمّل الحصص.'), findsOneWidget);
      expect(find.text('لا توجد حصص بعد'), findsNothing);
    });

    testWidgets('of a new member says the coach fills it', (tester) async {
      await _show(tester, [runningPackage], more: [mySessionsAllProvider.overrideWith((ref) async => const [])]);

      expect(find.text('سيظهر هنا كل ما يسجله مدربك من حصص.'), findsOneWidget);
    });
  });
}
