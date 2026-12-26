import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/billing/presentation/providers/billing_provider.dart';
import '../features/dashboard/presentation/providers/dashboard_provider.dart';
import '../features/members/presentation/providers/members_provider.dart';
import '../features/members/presentation/widgets/current_coach.dart';
import '../features/pt/presentation/providers/pt_providers.dart';

/// Reloads every number on the desk that a sale, a new or edited member, or a reviewed
/// session changes: the home numbers (every period), the running packages, the follow-up
/// lists, the members list, and the member's own profile and coach.
///
/// Each screen used to refresh only the list it happened to know about, so the home
/// screen and the members list kept the old numbers after a sale. With [memberId] only
/// that member's profile is reloaded; without it (pull to refresh) every open profile is.
void refreshAfterPackageChange(WidgetRef ref, [String? memberId]) {
  [
    ptDashboardProvider,
    dashboardProvider,
    activePackagesProvider,
    notConvertedTrialsProvider,
    pendingInterestsProvider,
    disputedSessionsProvider,
    membersProvider,
    ..._memberProviders(memberId),
  ].forEach(ref.invalidate);
}

List<ProviderOrFamily> _memberProviders(String? memberId) => memberId == null
    ? [memberPackagesProvider, memberCurrentCoachProvider, memberDetailProvider]
    : [memberPackagesProvider(memberId), memberCurrentCoachProvider(memberId), memberDetailProvider(memberId)];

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
