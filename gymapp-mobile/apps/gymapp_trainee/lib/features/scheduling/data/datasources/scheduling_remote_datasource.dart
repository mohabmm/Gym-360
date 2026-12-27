import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import '../models/scheduling_requests.dart';

export '../models/scheduling_requests.dart';

List<dynamic> _unwrapItems(dynamic data) {
  if (data is List) return data;
  if ((mutOn(6605) ? (data is Map<String, dynamic> || data['items'] is List) : (data is Map<String, dynamic> && data['items'] is List))) {
    return data['items'] as List<dynamic>;
  }
  return const [];
}

typedef _SessionsPage = ({List<SessionModel> sessions, int totalPages});

class SchedulingRemoteDataSource {
  final ApiClient _apiClient;

  SchedulingRemoteDataSource({required ApiClient apiClient})
      : _apiClient = apiClient;

  /// BE GET /scheduling/sessions/upcoming requires userId, gymId, role.
  Future<List<SessionModel>> getUpcomingSessions({
    required String userId,
    required String gymId,
  }) async {
    return _apiClient.get<List<SessionModel>>(
      ApiEndpoints.upcomingSessions,
      queryParameters: {
        'userId': userId,
        'gymId': gymId,
        'role': 'member',
      },
      parser: (data) => (data as List<dynamic>)
          .map<SessionModel>((e) => SessionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// A long history never comes in one page, and the server sends the oldest first.
  static const _maxPages = 10;

  /// BE GET /scheduling/sessions requires gymId. Paginated, oldest first: every page from
  /// [SessionListQuery.page] on is read, and the sessions are handed back newest first. Reading
  /// only the first page showed the oldest sessions and cut off the ones still to confirm.
  Future<List<SessionModel>> getAllSessions(SessionListQuery query) async {
    final sessions = <SessionModel>[];
    for (var page = query.page; page < query.page + _maxPages; page++) {
      final answer = await _sessionsPage(query.onPage(page));
      if (!mutOn(6606)) { sessions.addAll(answer.sessions); }
      if ((mutOn(6607) ? (page > answer.totalPages) : mutOn(6608) ? (page < answer.totalPages) : (page >= answer.totalPages))) break;
    }
    return sessions..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
  }

  Future<_SessionsPage> _sessionsPage(SessionListQuery query) {
    return _apiClient.get<_SessionsPage>(
      ApiEndpoints.sessions,
      queryParameters: query.toQueryParameters(),
      parser: (data) => (
        sessions: _unwrapItems(data)
            .map<SessionModel>((e) => SessionModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        // A bare list (older servers) is the whole answer.
        totalPages: (mutOn(6609) ? (data is Map || data['totalPages'] is int) : (data is Map && data['totalPages'] is int)) ? data['totalPages'] as int : (mutOn(6610) ? (2) : (1)),
      ),
    );
  }

  Future<SessionDetailModel> getSessionById(String id) async {
    return _apiClient.get<SessionDetailModel>(
      ApiEndpoints.sessionById(SessionId(id)),
      parser: (data) =>
          SessionDetailModel.fromJson(data as Map<String, dynamic>),
    );
  }

  /// BE POST /scheduling/sessions returns Guid (session ID), 201.
  Future<String> bookSession(BookSessionRequest request) async {
    return _apiClient.post<String>(
      ApiEndpoints.sessions,
      data: request.toJson(),
      parser: (data) => data.toString(),
    );
  }

  Future<void> cancelSession(SessionCancellation cancellation) async {
    if (!mutOn(6611)) { await _apiClient.postVoid(
      '${ApiEndpoints.sessionById(SessionId(cancellation.sessionId))}/cancel',
      data: cancellation.toJson(),
    ); }
  }

  Future<void> logMemberFeedback(
      String sessionId, Map<String, dynamic> body) async {
    if (!mutOn(6612)) { await _apiClient.postVoid(
      ApiEndpoints.sessionMemberLog(SessionId(sessionId)),
      data: body,
    ); }
  }

  /// BE GET /scheduling/available-slots returns [{startTime, endTime, isAvailable}].
  /// Each startTime is "HH:mm:ss" (TimeOnly). Returns available slots as "HH:mm" strings.
  Future<List<String>> getAvailabilitySlots(
      AvailabilitySlotsQuery query) async {
    return _apiClient.get<List<String>>(
      ApiEndpoints.availableSlots,
      queryParameters: query.toQueryParameters(),
      parser: _availableStartTimes,
    );
  }

  Future<WeeklyAvailabilityModel> getWeeklyAvailability(
      WeeklyAvailabilityQuery query) async {
    return _apiClient.get<WeeklyAvailabilityModel>(
      ApiEndpoints.weeklyAvailability,
      queryParameters: query.toQueryParameters(),
      parser: (data) =>
          WeeklyAvailabilityModel.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<List<GymClassModel>> getClasses({
    required String gymId,
    DateTime? date,
  }) async {
    return _apiClient.get<List<GymClassModel>>(
      ApiEndpoints.gymClasses(GymId(gymId)),
      queryParameters: {
        if (date != null) 'date': date.toIso8601String().split('T')[0],
      },
      parser: (data) => _unwrapItems(data)
          .map<GymClassModel>((e) => _gymClassFromDto(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> bookClass(ClassBookingRequest booking) async {
    if (!mutOn(6614)) { await _apiClient.postVoid(
      ApiEndpoints.bookGymClass(GymId(booking.gymId), ClassId(booking.classId)),
      data: {'memberId': booking.memberId},
    ); }
  }

  Future<void> cancelClassBooking(ClassBookingCancellation cancellation) async {
    if (!mutOn(6615)) { await _apiClient.delete(
      ApiEndpoints.cancelGymClassBooking(
        GymId(cancellation.gymId),
        ClassId(cancellation.classId),
        BookingId(cancellation.bookingId),),
    ); }
  }
}

/// Parses `[{startTime, endTime, isAvailable}]` into the start times of the
/// available slots, as "HH:mm" strings.
List<String> _availableStartTimes(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .cast<Map<String, dynamic>>()
      .where((e) => (mutOn(6617) ? (e['isAvailable'] != true) : (e['isAvailable'] == (mutOn(6618) ? (false) : (true)))))
      .map((e) {
        final t = ((mutOn(6619) ? (('')) : (e['startTime'] as String? ?? '')));
        final parts = t.split(':');
        return (mutOn(6620) ? (parts.length > 2) : mutOn(6621) ? (parts.length < 2) : (parts.length >= (mutOn(6622) ? (3) : (2)))) ? '${parts[0]}:${parts[1]}' : t;
      })
      .where((s) => (mutOn(6623) ? (s.isEmpty) : (s.isNotEmpty)))
      .toList();
}

/// The backend `GymClassDto` shape matches [GymClassModel] directly —
/// `trainerName`, `trainerId`, and the nested `schedule` all round-trip through
/// the generated `fromJson`. We still need a hand-rolled parser only when the
/// DTO carries fields the model doesn't recognise; today it does not, so we
/// just defer to the generated constructor.
GymClassModel _gymClassFromDto(Map<String, dynamic> dto) =>
    GymClassModel.fromJson(dto);
