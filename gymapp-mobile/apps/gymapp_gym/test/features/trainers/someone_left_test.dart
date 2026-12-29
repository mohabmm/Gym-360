import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/desk_jobs.dart' show settle, tapAndSettle;
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart';

const _nada = 'coach-2';
final _coaches = ApiEndpoints.gymTrainers(kGym);
final _staff = ApiEndpoints.gymStaff(kGym);
final _leaves = ApiEndpoints.gymTrainerLeaves(kGym, const TrainerId(kCoachId));

Json _client(String id, String name, int left) =>
    {'memberId': id, 'firstName': name, 'lastName': '', 'phoneNumber': '+201000000001', 'sessionsLeft': left};

/// A gym with Omar, whose clients Mona and Salma have sessions left.
class _Gym {
  final DeskApp desk;
  List<Json> coaches = [coachJson(GymWords.arabic), {...coachJson(GymWords.arabic), 'trainerId': _nada, 'firstName': 'ندى'}];
  List<Json> left = [];
  String? refusal;
  List<Json> clients = [_client('m-1', 'منى', 8), _client('m-2', 'سلمى', 2)];

  _Gym(WidgetTester tester, {String role = 'owner'}) : desk = DeskApp(tester, role: role) {
    final api = desk.server.api;
    api.adapter.onGet(_coaches, respond: (r) => api.adapter.ok(r.q('status') == 'left' ? left : coaches));
    api.adapter.onGet(
      ApiEndpoints.gymTrainerWork(kGym, const TrainerId(kCoachId)),
      respond: (_) => api.adapter.ok({
        'sessionsThisMonth': 14,
        'sessionsLeft': clients.fold<int>(0, (sum, c) => sum + (c['sessionsLeft']! as int)),
        'clients': clients,
      }),
    );
    api.adapter.onPost(
      _leaves,
      respond: (_) => refusal == null ? api.adapter.noContent() : api.adapter.error(409, code: refusal!, message: 'x'),
    );
  }
}

Future<void> _pick(WidgetTester tester, String field, String coach) async {
  await tapAndSettle(tester, find.byKey(ValueKey(field)));
  await tapAndSettle(tester, find.textContaining(coach).last);
}

void main() {
  useDeskPhone();

  testWidgets("a coach's page says who their clients are, what is left and this month's sessions (D-36)", (tester) async {
    final gym = _Gym(tester);
    await gym.desk.open('/trainers/$kCoachId');

    for (final text in ['عملاء معاه', 'حصص باقية ليهم', 'حصص الشهر ده', '14', '10', 'منى', 'باقي 8 حصص', 'اتصال', 'واتساب']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await gym.desk.close();
  });
  _coachLeavesTests();

  testWidgets('reception does not let anybody go', (tester) async {
    final gym = _Gym(tester, role: 'receptionist');
    await gym.desk.open('/trainers/$kCoachId');
    expect(find.byKey(const ValueKey('open-coach-leaves')), findsNothing);
    await gym.desk.close();
  });
  _staffLeavesTests();

  testWidgets('a coach who signed up is added with his phone alone (D-35)', (tester) async {
    final gym = _Gym(tester);
    const add = ApiEndpoints.identityStaffAddRegisteredTrainer;
    final api = gym.desk.server.api;
    var isKnown = false;
    api.adapter.onPost(add, respond: (_) => isKnown
        ? api.adapter.ok({'userId': kCoachId, 'firstName': 'عمر', 'lastName': 'سعيد'})
        : api.adapter.error(404, code: 'User.RegisteredCoachNotFound', message: 'x'));
    await gym.desk.open(RoutePaths.pendingTrainers);
    expect(find.textContaining('تمت معالجتها'), findsNothing);

    await tester.enterText(find.byType(TextField), '٠١٠٠٠٠٠٠٠٠١');
    await tapAndSettle(tester, find.byKey(const ValueKey('add-registered-coach')));
    expect(gym.desk.server.lastSent, {'contact': '01000000001'});
    expect(find.textContaining('مفيش مدرب سجّل بالرقم أو الإيميل ده'), findsOneWidget);

    isKnown = true;
    await tapAndSettle(tester, find.byKey(const ValueKey('add-registered-coach')));
    await settle(tester);
    expect(gym.desk.address, '/trainers/$kCoachId');
    await gym.desk.close();
  });
}

void _coachLeavesTests() {
  testWidgets('a coach leaves: everybody goes on with one coach, or a client with one of their own (D-14)', (tester) async {
    final gym = _Gym(tester);
    gym.coaches.add({...coachJson(GymWords.arabic), 'trainerId': 'coach-3', 'firstName': 'كريم'});
    await gym.desk.open('/trainers/$kCoachId');
    await tapAndSettle(tester, find.byKey(const ValueKey('open-coach-leaves')));

    expect(find.textContaining('معاه عميلين، وباقي لهم 10 حصص'), findsOneWidget);
    expect(gym.desk.enabled(find.byKey(const ValueKey('coach-leaves'))), isFalse, reason: 'nobody picked yet');

    await _pick(tester, 'everybody-goes-to', 'ندى');
    await _pick(tester, 'client-goes-to-m-2', 'كريم');
    await tapAndSettle(tester, find.byKey(const ValueKey('coach-leaves')));

    expect(gym.desk.server.lastSent, {
      'toTrainerId': _nada,
      'clients': [
        {'memberId': 'm-2', 'trainerId': 'coach-3'},
      ],
      'withoutCoach': false,
    });
    expect(find.text('كابتن عمر سعيد مابقاش في الجيم.'), findsOneWidget);
    expect(find.byKey(const ValueKey('coach-leaves')), findsNothing);
    await gym.desk.close();
  });

  testWidgets('with no other coach the door still closes, and the clients wait on the coaches page', (tester) async {
    final gym = _Gym(tester)..coaches = [coachJson(GymWords.arabic)];
    await gym.desk.open('/trainers/$kCoachId');
    await tapAndSettle(tester, find.byKey(const ValueKey('open-coach-leaves')));
    expect(find.textContaining('مفيش مدرب تاني في الجيم دلوقتي'), findsOneWidget);
    gym
      ..coaches = [{...coachJson(GymWords.arabic), 'trainerId': _nada, 'firstName': 'ندى'}]
      ..left = [{...coachJson(GymWords.arabic), 'status': 'Rejected'}];
    await tapAndSettle(tester, find.byKey(const ValueKey('coach-leaves')));
    expect(gym.desk.server.lastSent!['withoutCoach'], isTrue);

    await gym.desk.go(RoutePaths.trainers);
    await tapAndSettle(tester, find.textContaining('ساب الجيم ولسه له عملاء'));
    await _pick(tester, 'everybody-goes-to', 'ندى');
    await tapAndSettle(tester, find.text('انقل العملاء'));
    expect(gym.desk.server.lastSent!['toTrainerId'], _nada);
    await gym.desk.close();
  });

  testWidgets('a client sold to the coach meanwhile: the page says so and shows them', (tester) async {
    final gym = _Gym(tester)
      ..clients = []
      ..refusal = 'Gyms.ClientsNeedACoach.Conflict';
    await gym.desk.open('/trainers/$kCoachId');
    await tapAndSettle(tester, find.byKey(const ValueKey('open-coach-leaves')));
    gym.clients = [_client('m-9', 'هنا', 12)];
    await tapAndSettle(tester, find.byKey(const ValueKey('coach-leaves')));

    expect(find.text('المدرب معاه عملاء لسه باقي لهم حصص. اختار مين هيكمل معاهم.'), findsOneWidget);
    expect(find.text('هنا'), findsOneWidget);
    await gym.desk.close();
  });
}

void _staffLeavesTests() {
  group('staff', () {
    Json person(String id, String name, String role) => {
          'id': 'row-$id', 'gymId': kGymId, 'userId': id, 'role': role, 'firstName': name, 'lastName': 'علي',
          'email': '$id@gym.eg', 'phoneNumber': null, 'profilePhotoUrl': null,
        };

    Future<DeskApp> openStaff(WidgetTester tester, {required String role, Set<String> features = everyDeskFeature}) async {
      final desk = DeskApp(tester, role: role, features: features);
      desk.server.answersGet(_staff, [
        person(kDeskId, 'أنا', role == 'owner' ? 'Owner' : 'Manager'),
        person('u-2', 'رنا', 'Receptionist'),
        person('u-3', 'هبة', 'Manager'),
      ]);
      desk.server.accepts(ApiEndpoints.gymStaffLeaves(kGym, const UserId('u-2')));
      await desk.open(RoutePaths.staff);
      return desk;
    }

    testWidgets('the owner marks that a receptionist left, after one question', (tester) async {
      final desk = await openStaff(tester, role: 'owner');
      expect(find.text('ساب الجيم'), findsNWidgets(2));
      await tapAndSettle(tester, find.byKey(const ValueKey('staff-leaves-u-2')));
      expect(find.text('رنا علي ساب الجيم؟'), findsOneWidget);
      expect(desk.server.writes, isEmpty);

      await tapAndSettle(tester, find.byKey(const ValueKey('staff-leaves-confirm')));
      expect(desk.server.writes, ['POST ${ApiEndpoints.gymStaffLeaves(kGym, const UserId('u-2'))}']);
      expect(find.text('رنا علي مابقاش ضمن الموظفين.'), findsOneWidget);
      await desk.close();
    });

    testWidgets('a manager only a receptionist', (tester) async {
      final desk = await openStaff(tester, role: 'manager');
      expect(find.text('ساب الجيم'), findsOneWidget);
      await desk.close();
    });

    testWidgets('no permissions button while its page is switched off: it threw the owner home (D-15)', (tester) async {
      final desk = await openStaff(tester, role: 'owner', features: const {FeatureFlagKeys.ptPackages});
      expect(find.byIcon(Icons.security), findsNothing);
      await desk.close();
    });
  });
}
