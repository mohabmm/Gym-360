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
  test('My sessions asks for the member\'s last six months and the next two, a full page at a time', () async {
    final desk = _Desk();
    final container = ProviderContainer(overrides: [
      authProvider.overrideWith(SignedInMember.new),
      schedulingRepositoryProvider.overrideWithValue(desk),
    ]);
    addTearDown(container.dispose);
    await container.read(authProvider.future);

    await container.read(mySessionsAllProvider.future);

    final now = DateTime.now();
    expect(desk.asked.memberId, longNamedMember.id);
    expect(desk.asked.from, DateTime(now.year, now.month - 6, now.day));
    expect(desk.asked.to, DateTime(now.year, now.month + 2, now.day));
    expect(desk.asked.pageSize, SessionListQuery.maxPageSize);
  });
}
