import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/scheduling/data/datasources/scheduling_remote_datasource.dart';

import 'helpers/sample_payloads.dart';
import 'helpers/test_api_client.dart';

/// Scheduling — upcoming, sessions list, book session, cancel, member feedback,
/// available slots, classes list, book/cancel class.
void main() {
  late TestApiClient t;
  late SchedulingRemoteDataSource ds;

  setUp(() {
    t = buildTestApiClient();
    ds = SchedulingRemoteDataSource(apiClient: t.apiClient);
  });

  test('GET upcoming sessions', () async {
    t.adapter.onGet(
      ApiEndpoints.upcomingSessions,
      respond: (_) => t.adapter.ok([Samples.session()]),
    );
    final list =
        await ds.getUpcomingSessions(userId: 'user-1', gymId: 'gym-1');
    expect(list.first.durationMinutes, 60);
    expect(t.onlyRequest.q('role'), 'member');
  });

  test('GET /scheduling/sessions with filters', () async {
    t.adapter.onGet(
      ApiEndpoints.sessions,
      respond: (_) => t.adapter.ok([Samples.session()]),
    );
    await ds.getAllSessions(const SessionListQuery(
      gymId: 'gym-1',
      memberId: 'user-1',
      status: 'Scheduled',
      page: 3,
      pageSize: 15,
    ));
    final q = t.onlyRequest.query;
    expect(q['memberId']!.first, 'user-1');
    expect(q['status']!.first, 'Scheduled');
    expect(q['page']!.first, '3');
    expect(q['pageSize']!.first, '15');
  });

  test('My sessions asks for six months back to two months ahead and reads every page, newest first', () async {
    Map<String, dynamic> on(String id, String at, {String confirmation = 'Confirmed'}) =>
        {...Samples.session(), 'id': id, 'scheduledAt': at, 'status': 'Completed', 'memberConfirmation': confirmation};
    // The server sends the oldest first: the session still to confirm is on the last page.
    final pages = {
      '1': [on('march', '2026-03-02T09:00:00.000Z'), on('april', '2026-04-20T09:00:00.000Z')],
      '2': [on('to-confirm', '2026-12-24T09:00:00.000Z', confirmation: 'Pending')],
    };
    t.adapter.onGet(
      ApiEndpoints.sessions,
      respond: (request) => t.adapter.ok({
        'items': pages[request.q('page')],
        'page': int.parse(request.q('page')!),
        'pageSize': 100,
        'totalCount': 201,
        'totalPages': 2,
      }),
    );

    final sessions = await ds.getAllSessions(
      SessionListQuery.memberHistory(gymId: 'gym-1', memberId: 'user-1', today: DateTime(2026, 12, 26)),
    );

    expect(sessions.map((s) => s.id), ['to-confirm', 'april', 'march']);
    expect(sessions.first.memberConfirmation, 'Pending');
    final asked = t.adapter.recorded;
    expect(asked.map((r) => r.q('page')), ['1', '2']);
    expect(asked.first.q('from'), '2026-06-26');
    expect(asked.first.q('to'), '2027-02-26');
    expect(asked.first.q('pageSize'), '100');
  });

  test('GET /scheduling/sessions/{id} returns single session', () async {
    t.adapter.onGet(
      ApiEndpoints.sessionById(const SessionId('session-1')),
      respond: (_) => t.adapter.ok(Samples.session()),
    );
    final s = await ds.getSessionById('session-1');
    expect(s.trainerId, 'trainer-1');
    expect(s.sessionType, 'PT');
  });

  test('POST /scheduling/sessions books a session', () async {
    t.adapter.onPost(
      ApiEndpoints.sessions,
      respond: (_) => t.adapter.created('session-new'),
    );
    final id = await ds.bookSession(
      const BookSessionRequest(
        trainerId: 'trainer-1',
        date: '2026-04-20',
        time: '09:00',
        durationMinutes: 60,
        sessionType: 'PT',
      ),
    );
    expect(id, 'session-new');
    expect(t.onlyRequest.bodyAsMap!['durationMinutes'], 60);
  });

  test('Feature-gated booking surfaces FeatureGatedException', () async {
    t.adapter.onPost(
      ApiEndpoints.sessions,
      respond: (_) => t.adapter.rawResponse(403, {
        'data': null,
        'errors': [
          {
            'code': 'PLAN.FEATURE_NOT_AVAILABLE',
            'message': 'Upgrade to book trainers',
            'meta': {
              'feature': 'BOOK_TRAINER_SESSIONS',
              'requiredPlan': 'Pro',
            },
          },
        ],
      }),
    );
    await expectLater(
      ds.bookSession(
        const BookSessionRequest(
          trainerId: 't',
          date: '2026-04-20',
          time: '09:00',
          durationMinutes: 60,
          sessionType: 'PT',
        ),
      ),
      throwsA(isA<FeatureGatedException>()
          .having((e) => e.featureCode, 'featureCode', 'BOOK_TRAINER_SESSIONS')
          .having((e) => e.requiredPlan, 'requiredPlan', 'Pro')),
    );
  });

  test('POST /scheduling/sessions/{id}/cancel sends cancelledBy + reason',
      () async {
    t.adapter.onPost(
      '${ApiEndpoints.sessionById(const SessionId('session-1'))}/cancel',
      respond: (_) => t.adapter.noContent(),
    );
    await ds.cancelSession(const SessionCancellation(
      sessionId: 'session-1',
      cancelledBy: 'user-1',
      reason: 'Feeling unwell',
    ));
    expect(t.onlyRequest.bodyAsMap, {
      'cancelledBy': 'user-1',
      'reason': 'Feeling unwell',
    });
  });

  test('POST /scheduling/sessions/{id}/member-log stores member feedback',
      () async {
    t.adapter.onPost(
      ApiEndpoints.sessionMemberLog(const SessionId('session-1')),
      respond: (_) => t.adapter.noContent(),
    );
    await ds.logMemberFeedback('session-1', {
      'rating': 5,
      'rpe': 8,
      'notes': 'Strong session',
    });
    expect(t.onlyRequest.bodyAsMap!['rpe'], 8);
  });

  test('GET /scheduling/available-slots requires trainerId + gymId + date',
      () async {
    t.adapter.onGet(
      ApiEndpoints.availableSlots,
      respond: (_) => t.adapter.ok([Samples.availabilitySlot()]),
    );
    await ds.getAvailabilitySlots(AvailabilitySlotsQuery(
      trainerId: 'trainer-1',
      gymId: 'gym-1',
      date: DateTime.utc(2026, 4, 20),
    ));
    expect(t.onlyRequest.q('trainerId'), 'trainer-1');
    expect(t.onlyRequest.q('gymId'), 'gym-1');
    expect(t.onlyRequest.q('date'), '2026-04-20');
  });

  test('GET classes for a gym on a date', () async {
    t.adapter.onGet(
      ApiEndpoints.gymClasses(const GymId('gym-1')),
      respond: (_) => t.adapter.ok([Samples.gymClass()]),
    );
    final classes =
        await ds.getClasses(gymId: 'gym-1', date: DateTime.utc(2026, 4, 17));
    expect(classes.first.capacity, 20);
    expect(t.onlyRequest.q('date'), '2026-04-17');
  });

  test('POST book class sends memberId', () async {
    t.adapter.onPost(
      ApiEndpoints.bookGymClass(const GymId('gym-1'), const ClassId('class-1')),
      respond: (_) => t.adapter.noContent(),
    );
    await ds.bookClass(const ClassBookingRequest(
      gymId: 'gym-1',
      classId: 'class-1',
      memberId: 'user-1',
    ));
    expect(t.onlyRequest.bodyAsMap, {'memberId': 'user-1'});
  });

  test('DELETE class booking', () async {
    t.adapter.onDelete(
      ApiEndpoints.cancelGymClassBooking(const GymId('gym-1'), const ClassId('class-1'), const BookingId('book-1')),
      respond: (_) => t.adapter.noContent(),
    );
    await ds.cancelClassBooking(const ClassBookingCancellation(
      gymId: 'gym-1',
      classId: 'class-1',
      bookingId: 'book-1',
    ));
    expect(t.onlyRequest.method, 'DELETE');
  });
}
