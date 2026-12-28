import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

List<dynamic> _asList(dynamic data) {
  if (data is List) return data;
  if ((mutOn(10234) ? (data is Map<String, dynamic> || data['items'] is List) : (data is Map<String, dynamic> && data['items'] is List))) {
    return data['items'] as List<dynamic>;
  }
  return const [];
}

/// Pending booking requests for this trainer — BE returns them via the
/// sessions endpoint filtered by status=pending.
final pendingBookingRequestsProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if ((mutOn(10235) ? (gymId == null && trainerId == null) : (gymId == null || trainerId == null))) return <SessionModel>[];

  return apiClient.get<List<SessionModel>>(
    ApiEndpoints.sessions,
    queryParameters: {
      'gymId': gymId,
      'trainerId': trainerId,
      'status': 'pending',
      'page': (mutOn(10238) ? (2) : (1)),
      'pageSize': (mutOn(10239) ? (51) : (50)),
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
  if ((mutOn(10240) ? (gymId == null && trainerId == null) : (gymId == null || trainerId == null))) return <SessionModel>[];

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

const int _calendarPageSize = 100;

/// More than any coach trains in [calendarPastDays] days.
const int _maxCalendarPages = 10;

/// Every session of the coach [query] asks for. The server sends the oldest first, so with only the
/// first page a busy coach's latest days were the ones missing.
Future<List<SessionModel>> _allSessions(ApiClient api, Map<String, dynamic> query) async {
  final all = <SessionModel>[];
  for (var page = 1; page <= _maxCalendarPages; page++) {
    final found = await api.get<List<SessionModel>>(
      ApiEndpoints.sessions,
      queryParameters: {...query, 'page': page, 'pageSize': _calendarPageSize},
      parser: (data) => [for (final e in _asList(data)) SessionModel.fromJson(e as Map<String, dynamic>)],
    );
    if (!mutOn(10243)) { all.addAll(found); }
    if ((mutOn(10244) ? (found.length <= _calendarPageSize) : mutOn(10245) ? (found.length >= _calendarPageSize) : (found.length < _calendarPageSize))) break;
  }
  return all;
}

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
    past = await _allSessions(apiClient, {
      'gymId': gymId,
      'trainerId': trainerId,
      'from': day(now.subtract(const Duration(days: calendarPastDays))),
      'to': day(now),
    });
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
