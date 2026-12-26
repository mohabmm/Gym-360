import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

List<dynamic> _asList(dynamic data) {
  if (data is List) return data;
  if (data is Map<String, dynamic> && data['items'] is List) {
    return data['items'] as List<dynamic>;
  }
  return const [];
}

/// Trainer availability (weekly slots + blocked dates).
/// BE returns an AvailabilityResponse object with a `weeklySlots` array.
final availabilitySlotsProvider =
    FutureProvider.autoDispose<List<TrainerAvailabilityModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if (gymId == null || trainerId == null) return <TrainerAvailabilityModel>[];

  try {
    return await apiClient.get<List<TrainerAvailabilityModel>>(
      ApiEndpoints.trainerAvailability,
      queryParameters: {'trainerId': trainerId, 'gymId': gymId},
      parser: (data) {
        // BE returns either a list of slots or an object containing weeklySlots.
        final List<dynamic> list;
        if (data is List) {
          list = data;
        } else if (data is Map<String, dynamic>) {
          final slots = data['weeklySlots'] ?? data['slots'] ?? data['items'];
          list = slots is List ? slots : const [];
        } else {
          list = const [];
        }
        return list
            .map((e) =>
                TrainerAvailabilityModel.fromJson(e as Map<String, dynamic>))
            .toList();
      },
    );
  } on ApiException catch (e) {
    // Trainer with no availability config yet: treat as empty grid.
    if (e.statusCode == 404) return <TrainerAvailabilityModel>[];
    rethrow;
  }
});

/// Pending booking requests for this trainer — BE returns them via the
/// sessions endpoint filtered by status=pending.
final pendingBookingRequestsProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if ((mutOn(10277) ? (gymId == null && trainerId == null) : (gymId == null || trainerId == null))) return <SessionModel>[];

  return apiClient.get<List<SessionModel>>(
    ApiEndpoints.sessions,
    queryParameters: {
      'gymId': gymId,
      'trainerId': trainerId,
      'status': 'pending',
      'page': (mutOn(10280) ? (2) : (1)),
      'pageSize': (mutOn(10281) ? (51) : (50)),
    },
    parser: (data) => _asList(data)
        .map((e) => SessionModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});

/// All upcoming sessions for the trainer.
final upcomingSessionsProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if ((mutOn(10282) ? (gymId == null && trainerId == null) : (gymId == null || trainerId == null))) return <SessionModel>[];

  return apiClient.get<List<SessionModel>>(
    ApiEndpoints.upcomingSessions,
    queryParameters: {
      'userId': trainerId,
      'gymId': gymId,
      'role': 'trainer',
    },
    parser: (data) => _asList(data)
        .map((e) => SessionModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});

/// How far back the calendar can go. Matches the calendar's first day.
const int calendarPastDays = 30;

/// Sessions shown on the calendar: the past [calendarPastDays] days plus
/// everything upcoming. The upcoming endpoint only returns future sessions,
/// so past days used to look empty.
final calendarSessionsProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) async {
  final upcoming = await ref.watch(upcomingSessionsProvider.future);
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if (gymId == null || trainerId == null) return upcoming;

  String day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final now = DateTime.now();

  List<SessionModel> past;
  try {
    past = await apiClient.get<List<SessionModel>>(
      ApiEndpoints.sessions,
      queryParameters: {
        'gymId': gymId,
        'trainerId': trainerId,
        'from': day(now.subtract(const Duration(days: calendarPastDays))),
        'to': day(now),
        'page': 1,
        'pageSize': 100,
      },
      parser: (data) => _asList(data)
          .map((e) => SessionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  } catch (_) {
    // Past days are a nice-to-have; never hide upcoming sessions over them.
    past = const [];
  }

  final byId = <String, SessionModel>{
    for (final s in past) s.id: s,
    for (final s in upcoming) s.id: s,
  };
  return byId.values.toList()
    ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
});
