import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../features/clients/presentation/providers/client_providers.dart';
import '../features/nutrition/diet/diet_api.dart';
import '../features/plans/data/plan_access.dart';
import '../features/plans/data/plan_api.dart';
import '../features/plans/data/session_plan_days.dart';
import '../features/sessions/presentation/pt/exercises/exercise_progress_providers.dart';
import 'coach_lists.dart';
import 'router.dart';

/// Everything one client's page shows, each tab included.
List<ProviderOrFamily> clientPageProviders(String clientId) => [
      clientDetailProvider(clientId),
      clientJourneyProvider(clientId),
      clientExerciseProgressProvider(clientId),
      traineePlansProvider(clientId),
      coachPlanAccessProvider(clientId),
      sessionPlanDaysProvider(clientId),
      clientDietProvider(clientId),
    ];

/// The pages that only show what the desk, the client or the server may change meanwhile. A form is
/// not one of them: what the coach is writing is never read again under his hands.
const _listPages = {AppRoutes.home, AppRoutes.clients, AppRoutes.clientPackages};

final _clientPage = RegExp(r'^/clients/([^/]+)$');

/// Reads a page again each time it is opened or come back to: another page over it was closed, the
/// tab was chosen, the app came back to the front, or the net came back. The desk renews a package while the coach's
/// app is open, and the page he opens says so without a "refresh".
class PagesStayFresh {
  final GoRouter _router;
  final void Function(ProviderOrFamily provider) _invalidate;
  late final AppLifecycleListener _lifecycle;
  late String _onTop = _topPage;

  PagesStayFresh(this._router, this._invalidate) {
    _router.routerDelegate.addListener(_pageChanged);
    _lifecycle = AppLifecycleListener(onResume: () => _readAgain(_topPage));
  }

  void dispose() {
    _router.routerDelegate.removeListener(_pageChanged);
    _lifecycle.dispose();
  }

  String get _topPage {
    final open = _router.routerDelegate.currentConfiguration;
    return open.isEmpty ? '' : open.last.matchedLocation;
  }

  void netIsBack() => _readAgain(_topPage);

  void _pageChanged() {
    final page = _topPage;
    if (page == _onTop) return;
    _onTop = page;
    _readAgain(page);
  }

  void _readAgain(String page) {
    final clientId = _clientPage.firstMatch(page)?.group(1);
    if (clientId == null && !_listPages.contains(page)) return;
    refreshCoachLists(_invalidate);
    if (clientId != null) clientPageProviders(clientId).forEach(_invalidate);
  }
}

/// Kept alive by the app. Invalidates through the container: only what is already loaded is asked
/// for again.
final pagesStayFreshProvider = Provider<PagesStayFresh>((ref) {
  final pages = PagesStayFresh(ref.watch(routerProvider), ref.container.invalidate);
  ref.onDispose(pages.dispose);
  ref.listen(netMonitorProvider.select((net) => net.isOnline), (_, online) => online ? pages.netIsBack() : null);
  return pages;
});
