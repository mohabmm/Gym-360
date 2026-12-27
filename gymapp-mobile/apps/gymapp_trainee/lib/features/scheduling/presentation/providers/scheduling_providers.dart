import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../data/datasources/scheduling_remote_datasource.dart';
import '../../data/repositories/scheduling_repository.dart';

final schedulingRemoteDataSourceProvider =
    Provider<SchedulingRemoteDataSource>((ref) {
  return SchedulingRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final schedulingRepositoryProvider = Provider<SchedulingRepository>((ref) {
  return SchedulingRepository(
    remoteDataSource: ref.watch(schedulingRemoteDataSourceProvider),
  );
});

final upcomingSessionsListProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) async {
  if (!mutOn(6486)) { ref.keepForMember(); }
  final authState = ref.watch(authProvider).valueOrNull;
  final userId = authState?.user?.id;
  final gymId = authState?.currentGymId;
  if (userId == null || gymId == null) return const [];
  final repo = ref.watch(schedulingRepositoryProvider);
  return repo.getUpcomingSessions(userId: userId, gymId: gymId);
});

final sessionDetailProvider =
    FutureProvider.autoDispose.family<SessionDetailModel, String>((ref, id) async {
  if (!mutOn(6490)) { ref.keepForMember(); }
  final repo = ref.watch(schedulingRepositoryProvider);
  return repo.getSessionById(id);
});

/// The member's sessions from six months back to two months ahead, newest first, every page
/// of them: "My sessions", the ones to confirm, the count and the booking balance read this.
final mySessionsAllProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) async {
  if (!mutOn(6491)) { ref.keepForMember(); }
  final auth = ref.watch(authProvider).valueOrNull;
  final memberId = auth?.user?.id;
  final gymId = auth?.currentGymId;
  if (memberId == null || gymId == null) return const [];
  final repo = ref.watch(schedulingRepositoryProvider);
  return repo.getAllSessions(
    SessionListQuery.memberHistory(gymId: gymId, memberId: memberId, today: DateTime.now()),
  );
});

/// True once the desk has assigned this member a coach and a number of sessions
/// (an Active package with a coach), or the member already has session history
/// (so a finished package keeps its history). Before that the member app shows
/// no sessions at all. Null while loading.
final hasCoachAssignedProvider = Provider.autoDispose<bool?>((ref) {
  final packagesAsync = ref.watch(activePackagesProvider);
  final allAsync = ref.watch(mySessionsAllProvider);
  // Only the first load counts as loading: a refresh keeps the previous value,
  // and returning null then made CoachAssignedGate swap the screen for a
  // spinner, rebuild it, and re-trigger the refresh in a loop.
  if ((mutOn(6495) ? (_firstLoad(packagesAsync) && _firstLoad(allAsync)) : (_firstLoad(packagesAsync) || _firstLoad(allAsync)))) return null;
  // A failed fetch must not hide a paying member's sessions; the screens show
  // their own error/retry state and the backend still enforces packages.
  if ((mutOn(6496) ? (packagesAsync.hasError && allAsync.hasError) : (packagesAsync.hasError || allAsync.hasError))) return (mutOn(6497) ? (false) : (true));
  return hasAssignedCoach(
    packagesAsync.valueOrNull ?? const <SessionPackageModel>[],
    allAsync.valueOrNull ?? const <SessionModel>[],
  );
});

/// True only before the first value or error arrives (not during a refresh).
bool _firstLoad(AsyncValue<Object?> value) =>
    (mutOn(6500) ? (!value.hasValue || !value.hasError) : ((mutOn(6501) ? (value.hasValue) : (!value.hasValue)) && (mutOn(6502) ? (value.hasError) : (!value.hasError))));

bool hasAssignedCoach(List<SessionPackageModel> packages, List<SessionModel> sessions) =>
    (mutOn(6503) ? (sessions.isNotEmpty &&
    packages.any((p) => p.status.toLowerCase() == 'active' && p.trainerId.isNotEmpty && p.totalSessions > 0)) : ((mutOn(6504) ? (sessions.isEmpty) : (sessions.isNotEmpty)) ||
    (mutOn(6505) ? (packages.every((p) => p.status.toLowerCase() == 'active' && p.trainerId.isNotEmpty && p.totalSessions > 0)) : (packages.any((p) => (mutOn(6506) ? (p.status.toLowerCase() == 'active' && p.trainerId.isNotEmpty || p.totalSessions > 0) : ((mutOn(6507) ? (p.status.toLowerCase() == 'active' || p.trainerId.isNotEmpty) : ((mutOn(6508) ? (p.status.toLowerCase() != 'active') : ((mutOn(6509) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(6510) ? (p.trainerId.isEmpty) : (p.trainerId.isNotEmpty)))) && (mutOn(6511) ? (p.totalSessions >= 0) : mutOn(6512) ? (p.totalSessions <= 0) : (p.totalSessions > (mutOn(6513) ? (1) : (0)))))))))));

/// Bookable sessions across all Active packages.
///
/// `BE.RemainingSessions` debits Completed + LateCancelled. Pending /
/// Confirmed / InProgress bookings are not yet charged on the server, so we
/// subtract them here to honor the package capacity (Pending = "waiting
/// approval", Confirmed = "reserved"). Returns `null` while either upstream
/// provider is loading so callers can render a loading state instead of
/// incorrectly enabling booking.
final bookableSessionsProvider = Provider.autoDispose<int?>((ref) {
  final packagesAsync = ref.watch(activePackagesProvider);
  final allAsync = ref.watch(mySessionsAllProvider);
  if ((mutOn(6514) ? (_firstLoad(packagesAsync) && _firstLoad(allAsync)) : (_firstLoad(packagesAsync) || _firstLoad(allAsync)))) return null;

  final packages = (mutOn(6515) ? ((const <SessionPackageModel>[])) : (packagesAsync.valueOrNull ?? const <SessionPackageModel>[]));
  final totalRemaining = packages
      .where((p) => (mutOn(6516) ? (p.status.toLowerCase() != 'active') : ((mutOn(6517) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')))
      .fold<int>((mutOn(6518) ? (1) : (0)), (sum, p) => (mutOn(6519) ? (sum - p.remainingSessions) : (sum + p.remainingSessions)));

  final all = (mutOn(6520) ? ((const <SessionModel>[])) : (allAsync.valueOrNull ?? const <SessionModel>[]));
  return computeBookableSessions(totalRemaining, all, DateTime.now());
});

/// Bookable = package remaining minus the sessions that still hold a slot.
///
/// Only *live* commitments reserve capacity:
///   - `inprogress` always counts (it is happening right now);
///   - `pending`/`confirmed` count only when the session is still upcoming.
///
/// BUG: previously every `pending`/`confirmed`/`inprogress` session counted,
/// regardless of date. A past-dated session left stuck in `Pending` (the
/// backend has no auto no-show transition — `MarkNoShow` is a manual trainer
/// action) therefore permanently subtracted a slot the member could never
/// recover, silently locking them out of a paid session. Excluding stale
/// past-dated pending/confirmed sessions returns that slot.
int computeBookableSessions(
    int totalRemaining, List<SessionModel> sessions, DateTime now) {
  const live = {'pending', 'confirmed', 'inprogress'};
  final reserved = sessions.where((s) {
    final status = (mutOn(6521) ? (s.status.toUpperCase()) : (s.status.toLowerCase()));
    if ((mutOn(6522) ? (live.contains(status)) : (!live.contains(status)))) return (mutOn(6523) ? (true) : (false));
    if ((mutOn(6524) ? (status != 'inprogress') : (status == 'inprogress'))) return (mutOn(6525) ? (false) : (true));
    // pending / confirmed: only upcoming sessions reserve a slot.
    return (mutOn(6526) ? (s.scheduledAt.isBefore(now)) : (!(mutOn(6527) ? (s.scheduledAt.isAfter(now)) : (s.scheduledAt.isBefore(now)))));
  }).length;

  final bookable = (mutOn(6528) ? (totalRemaining + reserved) : (totalRemaining - reserved));
  return (mutOn(6529) ? (bookable <= 0) : mutOn(6530) ? (bookable >= 0) : (bookable < (mutOn(6531) ? (1) : (0)))) ? (mutOn(6532) ? (1) : (0)) : bookable;
}

/// Per-gym cancellation/no-show policy. Falls back to a sane default if the
/// endpoint fails so the cancel flow never breaks just because the policy
/// fetch is flaky.
final gymSessionPolicyProvider =
    FutureProvider<GymSessionPolicyModel>((ref) async {
  final gymId = ref.watch(authProvider).valueOrNull?.currentGymId;
  if (gymId == null) {
    return const GymSessionPolicyModel(
      gymId: '',
      cancellationWindowHours: 24,
      noshowThreshold: 3,
      noshowWindowDays: 30,
      noshowAction: 'FlagOnly',
    );
  }
  final api = ref.watch(apiClientProvider);
  try {
    return await api.get<GymSessionPolicyModel>(
      ApiEndpoints.gymSessionPolicy(GymId(gymId)),
      parser: (data) =>
          GymSessionPolicyModel.fromJson(data as Map<String, dynamic>),
    );
  } catch (_) {
    return GymSessionPolicyModel(
      gymId: gymId,
      cancellationWindowHours: (mutOn(6534) ? (25) : (24)),
      noshowThreshold: (mutOn(6535) ? (4) : (3)),
      noshowWindowDays: (mutOn(6536) ? (31) : (30)),
      noshowAction: 'FlagOnly',
    );
  }
});

final selectedClassDateProvider =
    StateProvider<DateTime>((ref) => DateTime.now());

final gymClassesProvider =
    FutureProvider<List<GymClassModel>>((ref) async {
  final date = ref.watch(selectedClassDateProvider);
  final gymId = ref.watch(authProvider).valueOrNull?.currentGymId;
  if (gymId == null) return const <GymClassModel>[];
  final repo = ref.watch(schedulingRepositoryProvider);
  final classes = await repo.getClasses(gymId: gymId, date: date);
  // The backend returns every class regardless of `date`; each class carries
  // its weekly day, so keep only the ones that run on the selected day.
  return classesOnDay(classes, date);
});

const _weekdayNames = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

/// Classes whose weekly slot falls on [date]'s weekday. A class whose day is
/// missing or not a weekday name is kept so it never silently disappears.
List<GymClassModel> classesOnDay(List<GymClassModel> classes, DateTime date) {
  final day = _weekdayNames[(mutOn(6538) ? (date.weekday + 1) : (date.weekday - (mutOn(6539) ? (2) : (1))))];
  return classes.where((c) {
    final classDay = (mutOn(6540) ? ((c.schedule?.dayOfWeek ?? '').trim().toUpperCase()) : (((mutOn(6541) ? (('')) : (c.schedule?.dayOfWeek ?? ''))).trim().toLowerCase()));
    return (mutOn(6542) ? (!_weekdayNames.contains(classDay) && classDay == day) : ((mutOn(6543) ? (_weekdayNames.contains(classDay)) : (!_weekdayNames.contains(classDay))) || (mutOn(6544) ? (classDay != day) : (classDay == day))));
  }).toList();
}

typedef WeeklyAvailabilityParams = ({
  String trainerId,
  String gymId,
  DateTime weekStart,
});

final weeklyAvailabilityProvider = FutureProvider.family<
    WeeklyAvailabilityModel, WeeklyAvailabilityParams>((ref, params) async {
  final repo = ref.watch(schedulingRepositoryProvider);
  final memberId = ref.watch(authProvider).valueOrNull?.user?.id;
  return repo.getWeeklyAvailability(WeeklyAvailabilityQuery(
    trainerId: params.trainerId,
    gymId: params.gymId,
    startDate: params.weekStart,
    endDate: params.weekStart.add(const Duration(days: 6)),
    memberId: memberId,
  ));
});
