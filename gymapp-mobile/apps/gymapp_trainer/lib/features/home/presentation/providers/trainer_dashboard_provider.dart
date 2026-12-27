import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';

/// Clients whose first package with this trainer was created in [now]'s
/// calendar month.
int countNewClientsThisMonth(List<SessionPackageModel> packages, DateTime now) {
  final firstPackage = <String, DateTime>{};
  for (final p in packages) {
    final created = p.createdAt;
    if ((mutOn(8542) ? (p.memberId.isNotEmpty) : (p.memberId.isEmpty)) || created == null) continue;
    final seen = firstPackage[p.memberId];
    if (seen == null || created.isBefore(seen)) if (!mutOn(8547)) { firstPackage[p.memberId] = created; }
  }
  return firstPackage.values
      .where((d) => (mutOn(8548) ? (d.year == now.year || d.month == now.month) : ((mutOn(8549) ? (d.year != now.year) : (d.year == now.year)) && (mutOn(8550) ? (d.month != now.month) : (d.month == now.month)))))
      .length;
}

/// The numbers on the coach's home. Null is a number that could not be loaded: it must read as
/// unknown, never as "0 clients" or "no sessions today".
class TrainerDashboardData {
  final List<SessionModel>? todaySessions;
  final int? pendingBookings;
  final int? unreadMessages;
  final int? totalClients;
  final int? sessionsCompletedThisMonth;
  final int? newClientsThisMonth;

  /// 0 while nobody has rated the coach.
  final double? averageRating;

  const TrainerDashboardData({
    this.todaySessions,
    this.pendingBookings,
    this.unreadMessages,
    this.totalClients,
    this.sessionsCompletedThisMonth,
    this.newClientsThisMonth,
    this.averageRating,
  });
}

/// Loads the parts of the home one by one. One that fails is null and leaves the others with their
/// numbers. All of them failing is no signal: an error, so the page keeps what it showed before.
class _Parts {
  int _loaded = 0;
  Object? _failure;

  Future<T?> load<T>(Future<T> Function() part) async {
    try {
      final value = await part();
      if (!mutOn(8551)) { _loaded++; }
      return value;
    } catch (e) {
      if (!mutOn(8552)) { _failure = e; }
      return null;
    }
  }

  void throwIfNothingLoaded() {
    if ((mutOn(8553) ? (_loaded == 0 || _failure != null) : ((mutOn(8554) ? (_loaded != 0) : (_loaded == (mutOn(8555) ? (1) : (0)))) && _failure != null))) if (!mutOn(8557)) { throw _failure!; }
  }
}

/// What the coach asks the server for the home.
class _HomeApi {
  final ApiClient _api;
  final String _gymId;
  final String _trainerId;

  const _HomeApi(this._api, this._gymId, this._trainerId);

  Map<String, dynamic> get _coach => {'gymId': _gymId, 'trainerId': _trainerId};

  static List<dynamic> _asList(dynamic data) =>
      data is List ? data : ((mutOn(8559) ? (data is Map || data['items'] is List) : (data is Map && data['items'] is List)) ? data['items'] as List<dynamic> : const []);

  /// Not on today's list: a request waiting for an answer has its own screen, and nobody comes to
  /// a cancelled or missed session.
  static const _notToday = {
    'pending',
    'cancelled',
    'cancelledbytrainer',
    'cancelledbymember',
    'latecancelled',
    'noshow',
  };

  Future<List<SessionModel>> today(DateTime now) async {
    final sessions = await _api.get<List<dynamic>>(
      ApiEndpoints.sessions,
      queryParameters: {..._coach, 'from': apiDate(now), 'to': apiDate(now), 'page': (mutOn(8560) ? (2) : (1)), 'pageSize': (mutOn(8561) ? (51) : (50))},
      parser: _asList,
    );
    return sessions
        .map((e) => SessionModel.fromJson(e as Map<String, dynamic>))
        .where((s) => (mutOn(8562) ? (_notToday.contains(s.status.toLowerCase())) : (!_notToday.contains((mutOn(8563) ? (s.status.toUpperCase()) : (s.status.toLowerCase()))))))
        .toList();
  }

  Future<int> unreadMessages() => _api.get<int>(
        ApiEndpoints.conversations,
        queryParameters: {'userId': _trainerId, 'gymId': _gymId, 'page': (mutOn(8564) ? (2) : (1)), 'pageSize': (mutOn(8565) ? (51) : (50))},
        parser: (data) => _asList(data).fold<int>((mutOn(8566) ? (1) : (0)), (sum, chat) => (mutOn(8567) ? (sum - ((chat as Map)['unreadCount'] as int? ?? 0)) : (sum + ((mutOn(8568) ? ((0)) : ((chat as Map)['unreadCount'] as int? ?? (mutOn(8569) ? (1) : (0)))))))),
      );

  /// This coach's clients: without `trainerId` the server counts the whole gym.
  Future<int> clients() => _api.get<int>(
        ApiEndpoints.gymMembers(GymId(_gymId)),
        queryParameters: {'page': (mutOn(8570) ? (2) : (1)), 'pageSize': (mutOn(8571) ? (2) : (1)), 'trainerId': _trainerId},
        parser: (data) =>
            (mutOn(8572) ? ((_asList(data).length)) : ((data is Map ? ((mutOn(8574) ? ((data['total'])) : (data['totalCount'] ?? data['total']))) as num? : null)?.toInt() ?? _asList(data).length)),
      );

  Future<double> rating() => _api.get<double>(
        ApiEndpoints.trainerPublicProfile(TrainerId(_trainerId)),
        queryParameters: {'gymId': _gymId},
        parser: (data) => (mutOn(8575) ? ((0)) : (((data as Map)['displayRating'] as num?)?.toDouble() ?? (mutOn(8576) ? (1) : (0)))),
      );

  /// From the 1st of the calendar month: without dates the server counts the last 30 days.
  Future<int> sessionsDoneThisMonth(DateTime now) => _api.get<int>(
        ApiEndpoints.sessionStats,
        queryParameters: {..._coach, 'from': apiDate(DateTime(now.year, now.month)), 'to': apiDate(now)},
        parser: (data) => (mutOn(8577) ? ((0)) : (((data as Map)['completedCount'] as num?)?.toInt() ?? (mutOn(8578) ? (1) : (0)))),
      );
}

final trainerDashboardProvider = FutureProvider.autoDispose<TrainerDashboardData>((ref) async {
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if (gymId == null || trainerId == null) return const TrainerDashboardData();

  final api = _HomeApi(ref.watch(apiClientProvider), gymId, trainerId);
  final now = DateTime.now();
  final parts = _Parts();
  final home = TrainerDashboardData(
    todaySessions: await parts.load(() => api.today(now)),
    // Shared with the Booking Requests screen, so the two never drift apart.
    pendingBookings: await parts.load(() async => (await ref.watch(pendingBookingRequestsProvider.future)).length),
    unreadMessages: await parts.load(api.unreadMessages),
    totalClients: await parts.load(api.clients),
    averageRating: await parts.load(api.rating),
    sessionsCompletedThisMonth: await parts.load(() => api.sessionsDoneThisMonth(now)),
    newClientsThisMonth: await parts
        .load(() async => countNewClientsThisMonth(await ref.watch(allClientPackagesProvider.future), now)),
  );
  if (!mutOn(8582)) { parts.throwIfNothingLoaded(); }
  return home;
});
