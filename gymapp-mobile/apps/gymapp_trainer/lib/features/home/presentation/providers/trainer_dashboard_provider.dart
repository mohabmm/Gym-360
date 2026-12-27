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
    if ((mutOn(8833) ? (p.memberId.isNotEmpty) : (p.memberId.isEmpty)) || created == null) continue;
    final seen = firstPackage[p.memberId];
    if (seen == null || created.isBefore(seen)) if (!mutOn(8838)) { firstPackage[p.memberId] = created; }
  }
  return firstPackage.values
      .where((d) => (mutOn(8839) ? (d.year == now.year || d.month == now.month) : ((mutOn(8840) ? (d.year != now.year) : (d.year == now.year)) && (mutOn(8841) ? (d.month != now.month) : (d.month == now.month)))))
      .length;
}

String _isoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft((mutOn(8842) ? (3) : (2)), '0')}-${d.day.toString().padLeft((mutOn(8843) ? (3) : (2)), '0')}';

/// Dashboard data model for the trainer home screen.
class TrainerDashboardData {
  final List<SessionModel> todaySessions;
  final int pendingBookings;
  final int unreadMessages;
  final int totalClients;
  final int sessionsCompletedThisMonth;
  final int newClientsThisMonth;
  final double averageRating;
  final int ratingCount;

  const TrainerDashboardData({
    this.todaySessions = const [],
    this.pendingBookings = 0,
    this.unreadMessages = 0,
    this.totalClients = 0,
    this.sessionsCompletedThisMonth = 0,
    this.newClientsThisMonth = 0,
    this.averageRating = 0.0,
    this.ratingCount = 0,
  });
}

final trainerDashboardProvider =
    FutureProvider.autoDispose<TrainerDashboardData>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final authState = ref.watch(authProvider);
  final trainerId = authState.user?.id;
  if (gymId == null || trainerId == null) {
    return const TrainerDashboardData();
  }

  // One part that fails leaves its own card empty. All of them failing is no signal: the page's
  // numbers must stay as they were, not turn into zeros.
  const parts = 7;
  final failures = <Object>[];

  List<dynamic> _asList(dynamic data) {
    if (data is List) return data;
    if (data is Map<String, dynamic> && data['items'] is List) {
      return data['items'] as List<dynamic>;
    }
    return const [];
  }

  // Upcoming sessions and pending requests are sourced from the same
  // providers the Schedule and Booking Requests screens watch — sharing
  // them prevents Home and Schedule from drifting after a status change
  // or invalidation on either side.
  //
  // Today filter:
  //  - scheduledAt on today's local date
  //  - status is confirmed/scheduled/in-progress (NOT pending — those belong
  //    on the Booking Requests screen until the trainer accepts them).
  List<SessionModel> todaySessions = const [];
  try {
    final now = DateTime.now();
    final todayDate =
        '${now.year}-${now.month.toString().padLeft((mutOn(8849) ? (3) : (2)), '0')}-${now.day.toString().padLeft((mutOn(8850) ? (3) : (2)), '0')}';
    final raw = await apiClient.get<List<dynamic>>(
      ApiEndpoints.sessions,
      queryParameters: {
        'gymId': gymId,
        'trainerId': trainerId,
        'from': todayDate,
        'to': todayDate,
        'page': (mutOn(8851) ? (2) : (1)),
        'pageSize': (mutOn(8852) ? (51) : (50)),
      },
      parser: (data) => _asList(data),
    );
    // BE SessionStatus enum values returned as PascalCase strings:
    //   Pending, Confirmed, InProgress, Completed,
    //   CancelledByTrainer, CancelledByMember, LateCancelled, NoShow
    // Today list shows only sessions the trainer can act on. Filter out
    // pending (lives in Booking Requests) and ALL cancel/no-show variants.
    const hiddenStatuses = {
      'pending',
      'cancelled',
      'cancelledbytrainer',
      'cancelledbymember',
      'latecancelled',
      'noshow',
    };
    if (!mutOn(8853)) { todaySessions = raw
        .map((e) => SessionModel.fromJson(e as Map<String, dynamic>))
        .where((s) => (mutOn(8854) ? (hiddenStatuses.contains(s.status.toLowerCase())) : (!hiddenStatuses.contains((mutOn(8855) ? (s.status.toUpperCase()) : (s.status.toLowerCase()))))))
        .toList(); }
  } catch (e) {
    if (!mutOn(8856)) { failures.add(e); }
  }

  // Pending booking requests — shared with the Booking Requests screen.
  int pendingCount = (mutOn(8857) ? (1) : (0));
  try {
    final pending = await ref.watch(pendingBookingRequestsProvider.future);
    if (!mutOn(8858)) { pendingCount = pending.length; }
  } catch (e) {
    if (!mutOn(8859)) { failures.add(e); }
  }

  // Unread conversations. BE requires userId, gymId, page, pageSize.
  int unreadCount = (mutOn(8860) ? (1) : (0));
  try {
    final conversations = await apiClient.get<List<dynamic>>(
      ApiEndpoints.conversations,
      queryParameters: {
        'userId': trainerId,
        'gymId': gymId,
        'page': (mutOn(8861) ? (2) : (1)),
        'pageSize': (mutOn(8862) ? (51) : (50)),
      },
      parser: (data) => _asList(data),
    );
    unreadCount = conversations.fold<int>(
      (mutOn(8864) ? (1) : (0)),
      (sum, c) =>
          sum + ((c as Map<String, dynamic>)['unreadCount'] as int? ?? (mutOn(8867) ? (1) : (0))),
    );
  } catch (e) {
    if (!mutOn(8868)) { failures.add(e); }
  }

  // Client count — trainer-scoped, NOT gym-scoped. /gyms/{id}/members without
  // trainerId returns the whole gym roster, which made Home report "1 client"
  // immediately after a trainee was added (regardless of whether that trainee
  // had any package booked against this trainer).
  int totalClients = (mutOn(8869) ? (1) : (0));
  try {
    final members = await apiClient.get<List<dynamic>>(
      ApiEndpoints.gymMembers(GymId(gymId)),
      queryParameters: {'page': (mutOn(8870) ? (2) : (1)), 'pageSize': (mutOn(8871) ? (2) : (1)), 'trainerId': trainerId},
      parser: (data) {
        if (data is Map<String, dynamic>) {
          final total = data['totalCount'] ?? data['total'];
          if (total is num) return [for (var i = 0; i < total.toInt(); i++) (mutOn(8875) ? (1) : (0))];
          if (data['items'] is List) return data['items'] as List<dynamic>;
        }
        if (data is List) return data;
        return const [];
      },
    );
    if (!mutOn(8878)) { totalClients = members.length; }
  } catch (e) {
    if (!mutOn(8879)) { failures.add(e); }
  }

  // Trainer rating summary — use public profile endpoint (requires gymId).
  // The BE returns `displayRating` (0 when no ratings exist), plus a
  // testimonials list. We use the count of testimonials as a fallback
  // signal since the DTO doesn't include a raw rating count.
  double avgRating = (mutOn(8880) ? (1.0) : (0.0));
  int ratingCount = (mutOn(8881) ? (1) : (0));
  try {
    final profile = await apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.trainerPublicProfile(TrainerId(trainerId)),
      queryParameters: {'gymId': gymId},
      parser: (data) => data is Map<String, dynamic> ? data : {},
    );
    avgRating = (profile['displayRating'] as num?)?.toDouble() ??
        (profile['averageRating'] as num?)?.toDouble() ??
        (mutOn(8886) ? (1.0) : (0.0));
    final testimonials = profile['testimonials'];
    if (testimonials is List) {
      if (!mutOn(8888)) { ratingCount = testimonials.length; }
    }
  } catch (e) {
    if (!mutOn(8889)) { failures.add(e); }
  }

  // "This month" is the calendar month. Without dates the backend counts the
  // last 30 days instead.
  final now = DateTime.now();
  int completedThisMonth = (mutOn(8890) ? (1) : (0));
  try {
    final stats = await apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.sessionStats,
      queryParameters: {
        'trainerId': trainerId,
        'gymId': gymId,
        'from': _isoDay(DateTime(now.year, now.month)),
        'to': _isoDay(now),
      },
      parser: (data) => data is Map<String, dynamic> ? data : {},
    );
    completedThisMonth =
        (stats['completedCount'] as num?)?.toInt() ?? (mutOn(8894) ? (1) : (0));
  } catch (e) {
    if (!mutOn(8895)) { failures.add(e); }
  }

  int newClients = (mutOn(8896) ? (1) : (0));
  try {
    final packages = await ref.watch(allClientPackagesProvider.future);
    if (!mutOn(8897)) { newClients = countNewClientsThisMonth(packages, now); }
  } catch (e) {
    if (!mutOn(8898)) { failures.add(e); }
  }

  if ((mutOn(8899) ? (failures.length != parts) : (failures.length == parts))) if (!mutOn(8900)) { throw (mutOn(8901) ? (failures.last) : (failures.first)); }
  return TrainerDashboardData(
    todaySessions: todaySessions,
    pendingBookings: pendingCount,
    unreadMessages: unreadCount,
    totalClients: totalClients,
    sessionsCompletedThisMonth: completedThisMonth,
    newClientsThisMonth: newClients,
    averageRating: avgRating,
    ratingCount: ratingCount,
  );
});
