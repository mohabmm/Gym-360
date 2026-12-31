import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../features/billing/data/package_payments.dart';
import '../features/billing/presentation/providers/billing_provider.dart';
import '../features/dashboard/presentation/providers/dashboard_provider.dart';
import '../features/members/presentation/providers/member_sessions.dart';
import '../features/members/presentation/providers/members_provider.dart';
import '../features/members/presentation/widgets/current_coach.dart';
import '../features/notices/data/notices.dart';
import '../features/pt/presentation/providers/pt_providers.dart';
import '../features/success_stories/data/stories.dart';

/// Reloads every number on the desk that a sale, a new or edited member, or a reviewed
/// session changes: the home numbers (every period), the running packages, the follow-up
/// lists, the members list, and the member's own profile, coach and payments.
///
/// Each screen used to refresh only the list it happened to know about, so the home
/// screen and the members list kept the old numbers after a sale. With [memberId] only
/// that member's profile is reloaded; without it (pull to refresh) every open profile is.
void refreshAfterPackageChange(WidgetRef ref, [String? memberId]) =>
    _deskNumbers(memberId).forEach(ref.invalidate);

/// The same reload for work that may end after its screen is gone (Back pressed while a
/// sale or a review is on its way). A screen's `ref` throws once the screen is disposed,
/// which left the old numbers on the home screen; the container lives as long as the app.
/// Take it with `ProviderScope.containerOf(context, listen: false)` before the await.
void refreshDeskNumbers(ProviderContainer container, [String? memberId]) =>
    _deskNumbers(memberId).forEach(container.invalidate);

/// After money was written down or corrected for [package]: its own account and every list it is in.
void refreshPackageMoney(ProviderContainer container, SessionPackageModel package) {
  container.invalidate(packagePaymentsProvider(package.id));
  refreshDeskNumbers(container, package.memberId);
}

/// A session taken back reaches its package a few seconds later: the card went on saying "8 left" right
/// after the question had said 9. Reads [before] again until its count moves, then every number once.
Future<void> refreshOnceCounted(ProviderContainer container, SessionPackageModel before) async {
  const every = Duration(seconds: 2);
  const tries = 8;
  for (var i = 0; i < tries; i++) {
    await Future<void>.delayed(every);
    try {
      final packages = await container.refresh(memberAllPackagesProvider(before.memberId).future);
      final now = packages.where((p) => p.id == before.id).firstOrNull;
      if (now == null || now.takenSessions != before.takenSessions) return refreshDeskNumbers(container, before.memberId);
    } catch (_) {
      return; // No connection, or the app is closed: the page reads itself again every minute.
    }
  }
}

List<ProviderOrFamily> _deskNumbers(String? memberId) => [
      ptDashboardProvider,
      dashboardProvider,
      activePackagesProvider,
      owedPackagesProvider,
      cancelledPackagesProvider,
      notConvertedTrialsProvider,
      finishedPackagesProvider,
      pendingInterestsProvider,
      disputedSessionsProvider,
      pendingStoriesProvider,
      membersProvider,
      unreadNoticesProvider,
      noticesProvider,
      ..._memberProviders(memberId),
    ];

/// What a member's profile shows: packages, current coach, details and payments.
List<ProviderOrFamily> _memberProviders(String? memberId) => memberId == null
    ? [memberSessionsProvider, memberPackagesProvider, memberAllPackagesProvider, memberCurrentCoachProvider, memberDetailProvider, memberPaymentsProvider]
    : [
        memberSessionsProvider(memberId),
        memberPackagesProvider(memberId),
        memberAllPackagesProvider(memberId),
        memberCurrentCoachProvider(memberId),
        memberDetailProvider(memberId),
        memberPaymentsProvider(memberId),
      ];

/// Keeps the desk's numbers true without anybody pulling a page down: they are read again when a page
/// is opened, when the app or the net comes back, and every minute while it stays open. Another
/// person at the desk, a coach or a member changes them all day, and the tablet kept the morning's.
class DeskStaysFresh extends ConsumerStatefulWidget {
  final Widget child;

  const DeskStaysFresh({super.key, required this.child});

  /// How often an open page is read again.
  static const everyMinute = Duration(minutes: 1);

  /// Two pages opened within this time are one reading.
  static const _sameReading = Duration(seconds: 3);

  @override
  ConsumerState<DeskStaysFresh> createState() => _DeskStaysFreshState();
}

class _DeskStaysFreshState extends ConsumerState<DeskStaysFresh> with WidgetsBindingObserver {
  late final GoRouterDelegate _pages = GoRouter.of(context).routerDelegate;
  Timer? _nextReading;
  Timer? _justRead;
  String? _page;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _page = _pageOnTop;
    _pages.addListener(_pageOpened);
    _readEveryMinute();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pages.removeListener(_pageOpened);
    _nextReading?.cancel();
    _justRead?.cancel();
    super.dispose();
  }

  String? get _pageOnTop {
    final open = _pages.currentConfiguration;
    return open.isEmpty ? null : open.last.matchedLocation;
  }

  void _pageOpened() {
    final page = _pageOnTop;
    if (page == _page) return;
    _page = page;
    if (_justRead == null) _read();
  }

  void _read() {
    if (!mounted) return;
    _justRead?.cancel();
    _justRead = Timer(DeskStaysFresh._sameReading, () => _justRead = null);
    refreshAfterPackageChange(ref);
  }

  void _readEveryMinute() {
    _nextReading?.cancel();
    _nextReading = Timer.periodic(DeskStaysFresh.everyMinute, (_) => _read());
  }

  /// Nothing is read while the tablet sleeps or another app is in front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _read();
      _readEveryMinute();
    } else if (state == AppLifecycleState.paused) {
      _nextReading?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(netMonitorProvider.select((net) => net.isOnline), (_, online) => online ? _read() : null);
    return widget.child;
  }
}
