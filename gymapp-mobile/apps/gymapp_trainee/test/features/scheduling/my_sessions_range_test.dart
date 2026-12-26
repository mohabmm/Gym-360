import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/scheduling/data/models/scheduling_requests.dart';
import 'package:gymapp_trainee/features/scheduling/data/repositories/scheduling_repository.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';

import '../../phone/phone_harness.dart';

/// Keeps what "My sessions" asked for.
class _Desk extends Fake implements SchedulingRepository {
  late SessionListQuery asked;

  @override
  Future<List<SessionModel>> getAllSessions(SessionListQuery query) async {
    asked = query;
    return const [];
  }
}

void main() {
  // Asked without dates, the server gives one month either side: the sessions of an older
  // package were missing from My sessions.
  test('My sessions asks for the member\'s own history, a full page at a time', () async {
    final desk = _Desk();
    final container = ProviderContainer(overrides: [
      authProvider.overrideWith(SignedInMember.new),
      schedulingRepositoryProvider.overrideWithValue(desk),
    ]);
    addTearDown(container.dispose);
    await container.read(authProvider.future);

    await container.read(mySessionsAllProvider.future);

    expect(desk.asked.memberId, longNamedMember.id);
    expect(desk.asked.pageSize, SessionListQuery.maxPageSize);
  });

  test('the history reaches at least six months back, and the weeks already booked ahead', () {
    final asked = SessionListQuery.memberHistory(gymId: 'g1', memberId: 'm1', today: DateTime(2026, 12, 26));

    expect(asked.from!.isAfter(DateTime(2026, 6, 26)), isFalse);
    expect(asked.to!.isBefore(DateTime(2027, 1, 26)), isFalse);
  });
}
