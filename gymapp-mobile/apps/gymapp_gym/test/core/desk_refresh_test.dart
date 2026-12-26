import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/desk_refresh.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/dashboard/presentation/screens/gym_dashboard_screen.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_list_screen.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/current_coach.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';

import '../helpers/desk_fixtures.dart';
import '../helpers/phone.dart';

const _oneMember = PaginatedResult(
  items: [longMember],
  meta: PaginationMeta(totalCount: 1, pageSize: 20, currentPage: 1, totalPages: 1),
);

/// Counts how many times the desk asked the server for each of its numbers.
class _Reads {
  final Map<String, int> _count = {};

  T _read<T>(String what, T answer) {
    _count[what] = (_count[what] ?? 0) + 1;
    return answer;
  }

  /// What was read exactly [times] times.
  Set<String> read(int times) => {
        for (final entry in _count.entries)
          if (entry.value == times) entry.key,
      };

  Set<String> get all => _count.keys.toSet();

  List<Override> get overrides => [
        ptDashboardProvider.overrideWith((ref, days) async => _read('home numbers ($days days)', deskNumbers())),
        activePackagesProvider.overrideWith((ref) async => _read('running packages', [runningPackage()])),
        notConvertedTrialsProvider.overrideWith((ref) async => _read('finished trials', [finishedTrial()])),
        pendingInterestsProvider.overrideWith((ref) async => _read('interested members', [lead()])),
        disputedSessionsProvider.overrideWith((ref) async => _read('sessions to review', [disputedSession()])),
        membersProvider.overrideWith((ref) async => _read('members list', _oneMember)),
        memberCurrentCoachProvider.overrideWith((ref, id) async => _read('coach of $id', runningPackage())),
        memberDetailProvider.overrideWith((ref, id) async => _read('profile of $id', longMember)),
      ];
}

/// A screen that shows every one of those numbers, with a button that stands for a sale.
class _EveryNumber extends ConsumerWidget {
  const _EveryNumber();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    for (final numbers in [
      ptDashboardProvider(30),
      ptDashboardProvider(ptThisMonth),
      activePackagesProvider,
      notConvertedTrialsProvider,
      pendingInterestsProvider,
      disputedSessionsProvider,
      membersProvider,
      memberCurrentCoachProvider(longMember.id),
      memberDetailProvider(longMember.id),
    ]) {
      ref.watch(numbers);
    }
    return Scaffold(
      body: TextButton(onPressed: () => refreshAfterPackageChange(ref, longMember.id), child: const Text('sell')),
    );
  }
}

void main() {
  testWidgets('after a sale every number the desk shows is read again', (tester) async {
    final reads = _Reads();
    await pumpOnPhone(tester, const _EveryNumber(), overrides: reads.overrides);
    expect(reads.read(1), hasLength(9));

    await tester.tap(find.text('sell'));
    await tester.pumpAndSettle();

    expect(reads.read(2), reads.all);
  });

  testWidgets('the home screen reads its numbers again when the app comes back to the front', (tester) async {
    final reads = _Reads();
    // Tall enough for the owner's numbers card under the follow-up rows.
    await pumpOnPhone(tester, const GymDashboardScreen(), overrides: reads.overrides, phone: const PhoneSetup(size: Size(390, 1600), textScale: 1));
    final onHome = reads.read(1);
    expect(onHome, containsAll(['home numbers (30 days)', 'finished trials', 'interested members', 'sessions to review']));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(reads.read(2), onHome);
  });

  testWidgets('pulling the members list down reloads the sessions-left numbers too', (tester) async {
    final reads = _Reads();
    await pumpOnPhone(tester, const MemberListScreen(), overrides: reads.overrides, phone: const PhoneSetup(size: bigPhone, textScale: 1));
    expect(reads.read(1), {'members list', 'running packages'});

    await tester.fling(find.text(longArabicName), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(reads.read(2), {'members list', 'running packages'});
  });
}
