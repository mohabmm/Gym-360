import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../features/billing/data/package_payments.dart';
import '../features/billing/presentation/providers/billing_provider.dart';
import '../features/dashboard/presentation/providers/dashboard_provider.dart';
import '../features/members/presentation/providers/members_provider.dart';
import '../features/members/presentation/widgets/current_coach.dart';
import '../features/pt/presentation/providers/pt_providers.dart';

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

List<ProviderOrFamily> _deskNumbers(String? memberId) => [
      ptDashboardProvider,
      dashboardProvider,
      activePackagesProvider,
      owedPackagesProvider,
      notConvertedTrialsProvider,
      pendingInterestsProvider,
      disputedSessionsProvider,
      membersProvider,
      ..._memberProviders(memberId),
    ];

/// What a member's profile shows: packages, current coach, details and payments.
List<ProviderOrFamily> _memberProviders(String? memberId) => memberId == null
    ? [memberPackagesProvider, memberAllPackagesProvider, memberCurrentCoachProvider, memberDetailProvider, memberPaymentsProvider]
    : [
        memberPackagesProvider(memberId),
        memberAllPackagesProvider(memberId),
        memberCurrentCoachProvider(memberId),
        memberDetailProvider(memberId),
        memberPaymentsProvider(memberId),
      ];

/// Reloads the desk numbers when the app comes back to the front: a tablet left on the
/// home screen overnight would otherwise still show yesterday's follow-ups.
class DeskRefreshOnResume extends ConsumerStatefulWidget {
  final Widget child;

  const DeskRefreshOnResume({super.key, required this.child});

  @override
  ConsumerState<DeskRefreshOnResume> createState() => _DeskRefreshOnResumeState();
}

class _DeskRefreshOnResumeState extends ConsumerState<DeskRefreshOnResume> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshAfterPackageChange(ref);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
