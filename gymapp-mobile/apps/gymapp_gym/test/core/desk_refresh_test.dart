import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/desk_refresh.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:gymapp_gym/features/dashboard/presentation/screens/gym_dashboard_screen.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_list_screen.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/current_coach.dart';
import 'package:gymapp_gym/features/notices/data/notices.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/widgets/pt_dashboard_card.dart';
import 'package:gymapp_gym/features/pt/presentation/widgets/pt_desk_home.dart';

import '../helpers/desk_fixtures.dart';
import '../helpers/phone.dart';

const _oneMember = PaginatedResult(
  items: [longMember],
  meta: PaginationMeta(totalCount: 1, pageSize: 20, currentPage: 1, totalPages: 1),
);

/// Counts how many times the desk asked the server for each of its numbers.
class _Reads {
  final Map<String, int> _count = {};

  /// Set to make every read fail from now on, as when the network is not back yet.
  bool down = false;

  T _read<T>(String what, T answer) {
    _count[what] = (_count[what] ?? 0) + 1;
    if (down) throw const ApiException(message: 'no network', errorCode: 'NETWORK_ERROR');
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
        finishedPackagesProvider.overrideWith((ref) async => _read('finished packages', const <FinishedPackage>[])),
        unreadNoticesProvider.overrideWith((ref) async => _read('new notices', 2)),
        disputedSessionsProvider.overrideWith((ref) async => _read('sessions to review', [disputedSession()])),
        membersProvider.overrideWith((ref) async => _read('members list', _oneMember)),
        memberCurrentCoachProvider.overrideWith((ref, id) async => _read('coach of $id', runningPackage())),
        memberDetailProvider.overrideWith((ref, id) async => _read('profile of $id', longMember)),
        memberPaymentsProvider.overrideWith((ref, id) async => _read('payments of $id', const <PaymentModel>[])),
        dashboardProvider.overrideWith((ref) async => _read('analytics numbers', const DashboardData(members: 321))),
        memberPackagesProvider.overrideWith((ref, id) async => _read('packages of $id', [runningPackage()])),
        activeGymProvider.overrideWith((ref) async => null),
      ];
}

/// A screen that shows every one of those numbers, with a button for a sale to one member
/// and one that stands for pulling a page down (no member named).
class _EveryNumber extends ConsumerWidget {
  const _EveryNumber();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    for (final numbers in [
      ptDashboardProvider(30),
      ptDashboardProvider(ptThisMonth),
      activePackagesProvider,
      notConvertedTrialsProvider,
      finishedPackagesProvider,
      unreadNoticesProvider,
      pendingInterestsProvider,
      disputedSessionsProvider,
      membersProvider,
      memberCurrentCoachProvider(longMember.id),
      memberDetailProvider(longMember.id),
      memberPaymentsProvider(longMember.id),
      memberPackagesProvider(longMember.id),
      dashboardProvider,
    ]) {
      ref.watch(numbers);
    }
    return Scaffold(
      body: Column(children: [
        TextButton(onPressed: () => refreshAfterPackageChange(ref, longMember.id), child: const Text('sell')),
        TextButton(onPressed: () => refreshAfterPackageChange(ref), child: const Text('pull')),
      ]),
    );
  }
}

/// The owner's numbers for "this month", as picked on the PT dashboard: only the last 30
/// days were read again.
class _MonthNumber extends ConsumerWidget {
  const _MonthNumber();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(ptDashboardProvider(ptThisMonth));
    return const SizedBox();
  }
}

/// The app comes back to the front after a while in the background.
Future<void> _comeBack(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

/// The two homes (PT gyms, and gyms with analytics on), each with a number it shows.
final _homes = <String, ({List<Override> flags, Finder number})>{
  'the desk home': (flags: const [], number: find.byType(PtTotalsGrid)),
  'the analytics home': (
    flags: [isFeatureEnabledProvider.overrideWith((ref, key) => key == FeatureFlagKeys.analytics)],
    number: find.text('321'),
  ),
};

/// The tablet wakes up before its network does: the reload on resume fails. The error
/// took the place of numbers that were fine a moment ago.
void _reloadThatFails() {
  for (final MapEntry(key: name, value: home) in _homes.entries) {
    testWidgets('$name keeps its numbers when the reload on coming back fails', (tester) async {
      final reads = _Reads();
      const tall = PhoneSetup(size: Size(390, 2400), textScale: 1);
      await pumpOnPhone(tester, const DeskStaysFresh(child: GymDashboardScreen()), overrides: [...reads.overrides, ...home.flags], phone: tall);
      expect(home.number, findsOneWidget);

      reads.down = true;
      await _comeBack(tester);

      expect(reads.read(2), isNotEmpty, reason: 'the home did try to reload');
      expect(home.number, findsOneWidget);
      expect(find.text('خطأ في تحميل البيانات'), findsNothing);
    });
  }
}

/// Pages the desk pulls down to refresh, each with a number that used to stay old: only the
/// lists the page itself knew about were read again.
void _pullingDown() {
  final pages = <String, (Widget, Finder, String)>{
    'the home page': (const PtDeskHome(), find.byKey(const ValueKey('desk-new-member')), 'home numbers ($ptThisMonth days)'),
    'a member profile': (MemberDetailScreen(memberId: longMember.id), find.text(longArabicName), 'coach of ${longMember.id}'),
  };
  for (final MapEntry(key: name, value: (page, handle, number)) in pages.entries) {
    testWidgets('pulling $name down reads all its numbers again', (tester) async {
      final reads = _Reads();
      const tall = PhoneSetup(size: Size(390, 1600), textScale: 1);
      await pumpOnPhone(tester, Column(children: [Expanded(child: page), const _MonthNumber()]), overrides: reads.overrides, phone: tall);
      final shown = reads.read(1);
      expect(shown, contains(number));

      await tester.fling(handle, const Offset(0, 800), 1000);
      await tester.pumpAndSettle();

      expect(reads.read(2), shown);
    });
  }
}

void main() {
  _reloadThatFails();
  _pullingDown();

  for (final (what, button) in [('after a sale', 'sell'), ('after a page is pulled down', 'pull')]) {
    testWidgets('$what every number the desk shows is read again', (tester) async {
      final reads = _Reads();
      await pumpOnPhone(tester, const _EveryNumber(), overrides: reads.overrides);
      expect(reads.read(1), hasLength(14));

      await tester.tap(find.text(button));
      await tester.pumpAndSettle();

      expect(reads.read(2), reads.all);
    });
  }

  testWidgets('the home screen reads its numbers again when the app comes back to the front', (tester) async {
    final reads = _Reads();
    // Tall enough for the owner's numbers card under the follow-up rows.
    await pumpOnPhone(tester, const DeskStaysFresh(child: GymDashboardScreen()), overrides: reads.overrides, phone: const PhoneSetup(size: Size(390, 1600), textScale: 1));
    final onHome = reads.read(1);
    expect(onHome, containsAll(['home numbers (30 days)', 'finished trials', 'interested members', 'sessions to review']));

    await _comeBack(tester);

    expect(reads.read(2), onHome);
  });

  // D-25: a request to buy sent at noon was not on the tablet that had been open since the morning.
  testWidgets('a page left open is read again every minute, and not while the app is in the background', (tester) async {
    final reads = _Reads();
    await pumpOnPhone(tester, const DeskStaysFresh(child: GymDashboardScreen()), overrides: reads.overrides, phone: const PhoneSetup(size: Size(390, 1600), textScale: 1));
    final onHome = reads.read(1);

    await tester.pump(DeskStaysFresh.everyMinute);
    await tester.pumpAndSettle();
    expect(reads.read(2), onHome);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(DeskStaysFresh.everyMinute * 3);
    expect(reads.read(2), onHome);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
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
