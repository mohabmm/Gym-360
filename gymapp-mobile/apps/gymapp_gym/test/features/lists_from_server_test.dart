import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/exercises/presentation/providers/exercises_provider.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/staff/presentation/providers/staff_provider.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../helpers/desk_server.dart';
import '../integration/helpers/test_api_client.dart';

final _members = ApiEndpoints.gymMembers(kGym);
final _trainers = ApiEndpoints.gymTrainers(kGym);
final _staff = ApiEndpoints.gymStaff(kGym);

/// A page of the members list as the API sends it: 20 a page.
Map<String, dynamic> _member(int n) =>
    {'memberId': 'm-$n', 'firstName': 'Member', 'lastName': '$n', 'email': 'm$n@gym.eg', 'phoneNumber': '+2010000000$n', 'role': 'trainee'};

void main() {
  _memberTests();
  _peopleTests();
}

void _memberTests() {
  /// Two pages; each answer is the member with the page's number.
  DeskServer twoPages() {
    final server = DeskServer();
    server.api.adapter.onGet(_members, respond: (request) {
      final page = int.parse(request.q('page')!);
      return server.api.adapter.ok(
        [_member(page)],
        meta: {'totalCount': 2, 'pageSize': 20, 'currentPage': page, 'totalPages': 2},
      );
    });
    return server;
  }

  test('"load more" keeps the first page and adds the second; past the end nothing more is asked', () async {
    final server = twoPages();
    final state = server.container();
    state.read(memberFilterProvider.notifier).state = const MemberFilter(page: 5);
    state.listen(memberFilterProvider, (_, __) {});

    final members = await state.read(membersProvider.future);

    expect(members.items.map((m) => m.id), ['m-1', 'm-2']);
    expect(members.items.first.phone, '+20100000001');
    expect(server.reads, hasLength(2));
  });

  test('the search and the status chip reach the server, trimmed', () async {
    final server = twoPages();
    final state = server.container();
    state.listen(memberFilterProvider, (_, __) {});
    state.read(memberFilterProvider.notifier).state = const MemberFilter(search: '  منى ', status: 'frozen');

    await state.read(membersProvider.future);

    final asked = server.api.adapter.recorded.single;
    expect((asked.q('search'), asked.q('status'), asked.q('plan')), ('منى', 'frozen', null));
  });

  test('a picker searches from the second letter, not the first', () async {
    final server = twoPages();
    final state = server.container();

    expect(await state.read(memberSearchProvider(' م ').future), isEmpty);
    expect(server.reads, isEmpty);
    expect((await state.read(memberSearchProvider(' منى ').future)).single.id, 'm-1');
    expect(server.api.adapter.recorded.single.q('search'), 'منى');
  });

  // The server compares a member's number as it was typed: «١٠٤٢» found nobody.
  test('a member number typed on an Arabic keyboard is searched as the number it is, names as typed', () async {
    final server = twoPages();
    final state = server.container();
    state.listen(memberFilterProvider, (_, __) {});
    state.read(memberFilterProvider.notifier).state = const MemberFilter(search: '١٠٤٢');

    await state.read(membersProvider.future);
    await state.read(memberSearchProvider('منى علي ٧').future);

    expect(server.api.adapter.recorded.map((asked) => asked.q('search')), ['1042', 'منى علي 7']);
  });

  test('a frozen member reads as frozen, whatever status came with them', () async {
    final server = DeskServer()
      ..answersGet(ApiEndpoints.gymMemberById(kGym, const MemberId('m-7')), {..._member(7), 'isFrozen': true, 'status': 'active'});

    expect((await server.container().read(memberDetailProvider('m-7').future)).status, 'frozen');
  });
}

void _peopleTests() {
  // Search looks only at what was loaded: exercise 101 was "not found".
  test('the exercise library is the whole library, not its first hundred', () async {
    final server = DeskServer();
    server.api.adapter.onGet(ApiEndpoints.exercises, respond: (asked) {
      final page = int.parse(asked.q('page')!);
      return server.api.adapter.ok({
        'items': [
          {'id': 'e-$page', 'name': 'Exercise $page', 'equipment': 'None', 'category': 'Strength', 'scope': 'Global'},
        ],
        'page': page,
        'pageSize': 100,
        'totalCount': 201,
        'totalPages': 3,
      });
    });

    final library = await server.container().read(exercisesProvider.future);

    expect(library.map((e) => e.name), ['Exercise 1', 'Exercise 2', 'Exercise 3']);
  });

  test('only coaches still waiting are on the approval list, whatever the server mixes in', () async {
    final server = DeskServer()
      ..answersGet(_trainers, [
        {'trainerId': 't-1', 'firstName': 'عمر', 'lastName': 'سعيد', 'status': 'Pending', 'phoneNumber': '+201112223334'},
        {'trainerId': 't-2', 'firstName': 'Ali', 'lastName': 'Samy', 'status': 'Approved'},
      ]);

    final waiting = await server.container().read(pendingTrainersProvider.future);

    expect(waiting.map((t) => (t.id, t.phone)), [('t-1', '+201112223334')]);
    expect(server.api.adapter.recorded.single.q('status'), 'pending');
  });

  test('a coach or staff member whose profile is missing still has something to be called', () async {
    final server = DeskServer()
      ..answersGet(_trainers, [{'trainerId': 'abcd-1234'}])
      ..answersGet(_staff, [
        {'id': 's-1', 'gymId': kGymId, 'userId': 'u1234567', 'role': 'Manager'},
        {'id': 's-2', 'gymId': kGymId, 'userId': 'u-2', 'role': 'Receptionist', 'firstName': 'هبة', 'lastName': 'سمير', 'phoneNumber': '+201000000009'},
      ]);
    final state = server.container();

    final coach = (await state.read(trainersProvider.future)).single;
    final [manager, reception] = await state.read(staffListProvider.future);

    expect('${coach.firstName} ${coach.lastName}', 'Trainer #abcd');
    expect((manager.name, manager.staffRole), ('Staff #u123', 'manager'));
    expect((reception.name, reception.phone, reception.staffRole), ('هبة سمير', '+201000000009', 'receptionist'));
  });

  test('a coach opened by an old link that is gone is an error, not somebody else', () async {
    final state = (DeskServer()..answersGet(_trainers, [{'trainerId': 't-1'}])).container();

    expect((await state.read(trainerDetailProvider('t-1').future)).id, 't-1');
    await expectLater(state.read(trainerDetailProvider('gone').future), throwsStateError);
  });

  test('"this month" asks for the numbers from the first of the month until now', () async {
    final server = DeskServer()..answersGet(ApiEndpoints.ptDashboard, const <String, Object>{});
    await server.container().read(ptDashboardProvider(ptThisMonth).future);

    final asked = server.api.adapter.recorded.single;
    final now = DateTime.now();
    expect(DateTime.parse(asked.q('from')!).toLocal(), DateTime(now.year, now.month));
    expect(now.difference(DateTime.parse(asked.q('to')!).toLocal()).inMinutes, 0);
    expect(asked.q('from'), endsWith('Z'), reason: 'the server reads these as UTC');
  });
}
