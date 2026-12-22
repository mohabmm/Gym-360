import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/active_packages_screen.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/assign_package_screen.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/package_templates_screen.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/screens/add_member_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_list_screen.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/current_coach.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/monthly_programs_card.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/not_converted_trials_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/package_interests_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/pt_dashboard_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/session_review_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/widgets/pt_desk_home.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../helpers/desk_fixtures.dart';
import '../helpers/phone.dart';

final _overrides = <Override>[
  notConvertedTrialsProvider.overrideWith((ref) async => [finishedTrial(), finishedTrial(daysAgo: 3)]),
  pendingInterestsProvider.overrideWith((ref) async => [lead(), lead(id: 'l2', requested: null, source: 'TrialRecap')]),
  disputedSessionsProvider.overrideWith((ref) async => [disputedSession()]),
  ptDashboardProvider.overrideWith((ref, days) async => deskNumbers()),
  membersProvider.overrideWith((ref) async => const PaginatedResult(
      items: [longMember, shortMember], meta: PaginationMeta(totalCount: 40, pageSize: 20, currentPage: 1, totalPages: 2))),
  memberDetailProvider.overrideWith((ref, id) async => longMember),
  memberCurrentCoachProvider.overrideWith((ref, id) async => runningPackage()),
  memberProgramUnlocksProvider.overrideWith((ref, id) async =>
      const [ProgramUnlockRow(trainerId: 'coach-long', trainerName: longEnglishName, unlocked: false)]),
  trainersProvider.overrideWith((ref) async => const [longCoach]),
  activePackagesProvider.overrideWith((ref) async => [runningPackage(), runningPackage(id: 'p2', total: 30, left: 1)]),
  packageTemplatesProvider.overrideWith((ref) async => templates),
  managedPackageTemplatesProvider.overrideWith((ref) async => templates),
];

/// The screens the desk uses every day, as a long-named member and coach fill them.
final _screens = <String, Widget Function()>{
  'home': () => const PtDeskHome(),
  'PT numbers': () => const PtDashboardScreen(),
  'members list': () => const MemberListScreen(),
  'member page': () => const MemberDetailScreen(memberId: 'member-long'),
  'add member': () => const AddMemberScreen(),
  'active packages': () => const ActivePackagesScreen(),
  'assign package': () => const AssignPackageScreen(initialMemberId: 'member-long'),
  'package templates': () => const PackageTemplatesScreen(),
  'package requests': () => const PackageInterestsScreen(),
  'finished trials': () => const NotConvertedTrialsScreen(),
  'sessions to review': () => const SessionReviewScreen(),
};

/// Every demo-path screen on a small iPhone, a common Android and a current iPhone, in Arabic
/// and English, with the text size turned up. A row that runs off the screen fails the test.
void main() {
  testScreensFitPhones(_screens, overrides: _overrides);

  testWidgets('the owner numbers under the home tiles fit a small phone', (tester) async {
    await pumpOnPhone(tester, const PtDeskHome(), overrides: _overrides);

    await tester.scrollUntilVisible(find.text('الحصص المسجلة'), 200);
    await tester.pumpAndSettle();

    expect(find.text('1234'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
