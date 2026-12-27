import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/login_screen.dart';
import 'package:gymapp_trainer/features/clients/data/intake_form.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_detail_screen.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/client_packages_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/exercise_progress_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_template_picker.dart';

import '../exercise_progress_fixtures.dart';
import 'phone_harness.dart';

const _package = SessionPackageModel(
    id: 'p2', memberId: 'm2', memberName: longClientName, name: 'Custom: 12 sessions', totalSessions: 12, remainingSessions: 2);

const _client = UserModel(
  id: 'm2',
  email: 'abdelrahman.mohamed.elsharkawy@firstgym-egypt.com',
  firstName: 'عبدالرحمن محمد',
  lastName: 'عبدالعزيز الشرقاوي',
  role: 'Member',
);

const _pushDay = PlanDayModel(key: 'w1d1', title: 'Push', titleAr: 'دفع – صدر وأكتاف وتراي', exercises: [
  PlanExerciseModel(key: 'e1', name: 'Bench press', sets: 3, reps: '8-10'),
]);

SessionPlanDays _plan() => SessionPlanDays(
      planId: 'plan-1',
      slots: PlanSlot.of(const PlanDocumentModel(weeks: [
        PlanWeekModel(week: 1, days: [_pushDay])
      ])),
      suggestedKey: 'w1d1',
    );

List<Override> _coach() => [
      featureFlagServiceProvider.overrideWithValue(PtFlags()),
      allClientPackagesProvider.overrideWith((ref) async => const [_package]),
      clientNameByIdProvider.overrideWithValue(const {}),
      clientDetailProvider('m2').overrideWith((ref) async => const ClientDetailData(
            user: _client,
            activePackage: _package,
            intake: IntakeForm(fitnessLevel: 'Intermediate', injuries: 'خشونة في الركبة الشمال من سنتين ومحتاج أخد بالي من القرفصاء'),
          )),
      clientJourneyProvider.overrideWith((ref, id) async => throw ApiException(message: 'not needed here')),
      sessionPlanDaysProvider.overrideWith((ref, id) async => _plan()),
      sessionLibraryAvailableProvider.overrideWith((ref) => true),
      clientExerciseProgressProvider('c1').overrideWith((ref) async => trialBoard()),
    ];

void _clientPageTests() {
  testWidgets('client page: long name, email and injuries fit, the level reads in Arabic', (tester) async {
    await pumpOnPhone(tester, const ClientDetailScreen(clientId: 'm2'), overrides: _coach());

    expect(tester.takeException(), isNull);
    expect(find.text('متوسط'), findsOneWidget);
    expect(find.textContaining('خشونة'), findsOneWidget);
    expect(find.text('Intermediate'), findsNothing);
  });

  testWidgets('client page: the package card says how many sessions are left, with a bar', (tester) async {
    await pumpOnPhone(tester, const ClientDetailScreen(clientId: 'm2'), phone: Phone.android, overrides: _coach());

    final card = find.byKey(const ValueKey('active-package-card'));
    expect(find.descendant(of: card, matching: find.text('مخصصة: 12 حصة')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('متبقي 2 من 12')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byType(LinearProgressIndicator)), findsOneWidget);
  });
}

void _exerciseScreenTests() {
  testWidgets('session exercises: on a narrow phone "Start over" is an icon, so the title stays whole', (tester) async {
    await pumpOnPhone(tester, const SessionExercisesScreen(sessionId: 's9', clientId: 'c1'), overrides: _coach());

    expect(tester.takeException(), isNull);
    expect(tester.widget(find.byKey(const ValueKey('start-empty'))), isA<IconButton>());
    expect(find.byTooltip('ابدأ من جديد'), findsOneWidget);
  });

  testWidgets('session exercises: where there is room "Start over" keeps its words', (tester) async {
    await pumpOnPhone(tester, const SessionExercisesScreen(sessionId: 's9', clientId: 'c1'), phone: Phone.iphone, overrides: _coach());

    expect(tester.takeException(), isNull);
    expect(find.text('ابدأ من جديد'), findsOneWidget);
  });
}

void main() {
  _clientPageTests();
  _exerciseScreenTests();

  testWidgets('packages: a long client and package name fit, with the same "left of" wording', (tester) async {
    await pumpOnPhone(tester, const ClientPackagesScreen(), overrides: _coach());

    expect(tester.takeException(), isNull);
    expect(find.text('متبقي 2 من 12'), findsOneWidget);
  });

  /// Before: "No account? Register" was one row and ran off a narrow screen with large text.
  testWidgets('login fits a small phone with large text', (tester) async {
    await pumpOnPhone(tester, const LoginScreen());

    expect(tester.takeException(), isNull);
    expect(find.text('سجّل الآن'), findsOneWidget);
  });
}
