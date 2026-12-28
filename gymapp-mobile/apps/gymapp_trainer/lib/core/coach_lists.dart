import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/clients/presentation/providers/client_providers.dart';
import '../features/communication/presentation/providers/communication_providers.dart';
import '../features/home/presentation/providers/trainer_dashboard_provider.dart';
import '../features/plans/data/coach_overview.dart';
import '../features/revenue/presentation/providers/revenue_providers.dart';
import '../features/scheduling/presentation/providers/scheduling_providers.dart';

/// Everything the Home and "My clients" screens show: today's numbers and schedule, the clients
/// and their packages, who has no plan or went quiet, upcoming sessions and unread notifications.
final List<ProviderOrFamily> coachListProviders = [
  trainerDashboardProvider,
  allClientPackagesProvider,
  clientRosterProvider,
  coachPlanOverviewProvider,
  upcomingSessionsProvider,
  unreadNotificationCountProvider,
];

/// Reloads [coachListProviders]. Call it after anything that changes them (a session logged, a
/// plan saved, a booking made), on pull-to-refresh, and when the app comes back to the front.
/// Pass `ref.invalidate` or a container's `invalidate`.
void refreshCoachLists(void Function(ProviderOrFamily provider) invalidate) => coachListProviders.forEach(invalidate);

/// For what [refreshCoachLists] reloads behind the coach's back (the app came back with a bad
/// signal, something was saved on another page): a reload that is running or has failed keeps
/// showing what was already on screen. Only a first load that fails shows the error.
extension LastData<T> on AsyncValue<T> {
  R whenLastData<R>({
    required R Function(T data) data,
    required R Function() loading,
    required R Function(Object error, StackTrace stackTrace) error,
  }) =>
      when(skipLoadingOnReload: (mutOn(7558) ? (false) : (true)), skipError: (mutOn(7559) ? (false) : (true)), data: data, loading: loading, error: error);

  /// `whenData` that keeps the data too: Riverpod's own drops it once a reload has failed.
  AsyncValue<R> lastDataAs<R>(R Function(T data) convert) =>
      (mutOn(7560) ? (!(hasValue)) : (hasValue)) ? AsyncData(convert(requireValue)) : whenData(convert);
}
