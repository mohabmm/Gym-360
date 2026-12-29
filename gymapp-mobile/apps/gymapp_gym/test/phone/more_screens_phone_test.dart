import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/screens/edit_member_screen.dart';
import 'package:gymapp_gym/core/first_login.dart';
import 'package:gymapp_gym/core/give_first_password.dart';
import 'package:gymapp_gym/features/staff/presentation/screens/add_staff_screen.dart';
import 'package:gymapp_gym/features/trainers/data/coach_work.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/add_trainer_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/coach_leaves_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/pending_trainer_approval_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/trainer_detail_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/trainer_list_screen.dart';
import 'package:gymapp_gym/features/auth/presentation/screens/login_screen.dart';

import '../helpers/desk_fixtures.dart';
import '../helpers/phone.dart';

final _overrides = <Override>[
  memberDetailProvider.overrideWith((ref, id) async => longMember),
  trainersProvider.overrideWith((ref) async => const [longCoach, longCoach, longCoach, longCoach, longCoach, longCoach]),
  pendingTrainersProvider.overrideWith((ref) async => const [longCoach]),
  trainerDetailProvider.overrideWith((ref, id) async => longCoach),
  coachWorkProvider.overrideWith((ref, id) async => const CoachWork(
        sessionsThisMonth: 118,
        sessionsLeft: 240,
        clients: [CoachClient(memberId: 'm-1', name: longArabicName, sessionsLeft: 11)],
      )),
];

class _OpensAddedDialog extends StatelessWidget {
  const _OpensAddedDialog();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showFirstLoginDialog(
                context,
                const FirstLogin(
                    name: longArabicName, email: 'abdelrahman.abdelaziz.elmansoury@first-gym-newcairo.com', phone: '+201001234567', memberNumber: '100245', initialPassword: 'first-password-from-the-api')),
            child: const Text('open'),
          ),
        ),
      );
}

final _screens = <String, Widget Function()>{
  'login': () => const LoginScreen(),
  'coaches list': () => const TrainerListScreen(),
  'coach page': () => const TrainerDetailScreen(trainerId: 'coach-long'),
  'a coach leaves': () => const CoachLeavesScreen(coach: longCoach),
  'pending coaches': () => const PendingTrainerApprovalScreen(),
  'add coach': () => const AddTrainerScreen(),
  'add staff': () => const AddStaffScreen(),
  'edit member': () => const EditMemberScreen(memberId: 'member-long'),
};

/// The rest of the desk's screens on the smallest and the largest phone, with large text.
void main() {
  testScreensFitPhones(_screens, overrides: _overrides, sizes: const [smallPhone, bigPhone]);

  testWidgets('the member-added dialog fits a small phone with a long name and email', (tester) async {
    await pumpOnPhone(tester, const _OpensAddedDialog());

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('first-login-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"New password" for a member with no email fits a small phone while the email is typed', (tester) async {
    await pumpOnPhone(
      tester,
      Scaffold(
        body: GiveFirstPasswordButton(
          person: longMember.copyWith(email: 'imported-0007-abc@gymapp.local'),
          app: LoginApp.member,
          refresh: (_) {},
        ),
      ),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);

    await tester.tap(find.byKey(const ValueKey('give-first-password')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('give-first-password-email')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
