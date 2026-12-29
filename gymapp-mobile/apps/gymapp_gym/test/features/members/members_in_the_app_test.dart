import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart';

const _create = ApiEndpoints.identityStaffCreateUser;
const _sell = ApiEndpoints.quickAssignPackage;
const _profile = '/members/$kMemberId';
final _members = ApiEndpoints.gymMembers(kGym);
final _freeze = ApiEndpoints.gymMemberFreeze(kGym, const MemberId(kMemberId));
final _member = ApiEndpoints.gymMemberById(kGym, const MemberId(kMemberId));
const _forbidden = 'ليس لديك صلاحية لتنفيذ هذا الإجراء.';

extension on DeskApp {
  Future<void> typeMember(WidgetTester tester, {String phone = '٠١٠١٢٣٤٥٦٧٨', String nationalId = ''}) async {
    for (final (i, text) in ['نور', 'حسن', phone, 'nour@mail.eg', nationalId].indexed) {
      await tester.enterText(find.byType(TextFormField).at(i), text);
    }
  }

  /// The coach, and sessions for 960 that are not one of the gym's packages.
  Future<void> pickCoach(WidgetTester tester, {String sessions = '٨', String price = '960'}) async {
    await tap(find.byKey(const ValueKey('assign-trainer')));
    await tapText('عمر سعيد');
    await tap(find.byKey(const ValueKey('assign-template')));
    await tapText('عدد وسعر تاني');
    await tester.enterText(find.byKey(const ValueKey('assign-sessions')), sessions);
    await tester.enterText(find.byKey(const ValueKey('assign-price')), price);
  }

  Future<void> addMember() => tap(find.widgetWithText(AppButton, 'إضافة العضو'));

  /// On the page that sells: the coach, and another number and price.
  Future<void> pickSale(WidgetTester tester, {required Key what, required String sessions, String? price}) async {
    await tap(find.byKey(const ValueKey('trainer-dropdown')));
    await tapText('عمر سعيد');
    await tap(find.byKey(what));
    await tester.enterText(find.byKey(const ValueKey('assign-sessions')), sessions);
    if (price != null) await tester.enterText(find.byKey(const ValueKey('assign-price')), price);
    await tester.pump();
  }

  Future<void> sell() async {
    await tap(find.byKey(const ValueKey('assign-package')));
    await tapText('تأكيد');
  }

  /// What the last read of the members list asked for.
  Map<String, String> get asked {
    final read = server.api.adapter.recorded.lastWhere((r) => r.method == 'GET' && r.path == _members);
    return {for (final key in ['search', 'status', 'page']) if (read.q(key) case final value?) key: value};
  }
}

void main() {
  useDeskPhone();
  _addTests();
  _existingTests();
  _coachTests();
  _profileTests();
  _listTests();
}

void _addTests() {
  // «يجب أن يكون 14 رقمًا» was the answer to 14 digits typed on an Arabic keyboard, and the
  // WhatsApp button was missing for a phone typed on one.
  testWidgets('a member typed on an Arabic keyboard is added with their coach and sessions, and can be sent the app on WhatsApp', (tester) async {
    final app = DeskApp(tester)..server.accepts(_sell);
    app.server.api.adapter.instead(_create).post({'userId': 'new-1', 'memberNumber': '1043', 'initialPassword': 'first-pass'});
    app.server.answersGet(ApiEndpoints.sessionPackages, <Object>[]);
    await app.open(RoutePaths.members);
    await app.push(RoutePaths.addMember);
    await app.typeMember(tester, nationalId: '٢٩٨٠١٠١١٢٣٤٥٦٧');
    await app.pickCoach(tester);
    await app.addMember();

    expect(app.sent('POST', _create).single, {
      'firstName': 'نور',
      'lastName': 'حسن',
      'phone': '01012345678',
      'email': 'nour@mail.eg',
      'nationalId': '29801011234567',
    });
    expect(app.sent('POST', _sell).single, {
      'gymId': kGymId,
      'trainerId': kCoachId,
      'memberId': 'new-1',
      'sessionCount': 8,
      'assignedBy': kDeskId,
      'totalPrice': 960,
      'paymentMethod': 'Cash',
    });
    expect(find.byKey(const ValueKey('first-login-whatsapp')), findsOneWidget);
    await app.tapText('تم');
    expect(app.address, RoutePaths.members);
    await app.close();
  });

  testWidgets('a national ID that is not 14 digits is stopped; an empty one is not asked for', (tester) async {
    final app = DeskApp(tester)..server.refusesPost(_create, 403, 'FORBIDDEN');
    await app.open(RoutePaths.addMember);
    await app.typeMember(tester, nationalId: '298');
    await app.pickCoach(tester);
    await app.addMember();
    expect(find.text('يجب أن يكون 14 رقمًا'), findsOneWidget);
    expect(app.server.writes, isEmpty);

    await app.typeMember(tester);
    await app.addMember();
    expect(app.sent('POST', _create).single!.keys, isNot(contains('nationalId')));
    expect(find.text(_forbidden), findsOneWidget);
    expect(app.enabled(find.widgetWithText(AppButton, 'إضافة العضو')), isTrue, reason: 'ready to try again');
    await app.close();
  });

  testWidgets('the sessions refused after the member was added: the desk picks again and lands on their profile', (tester) async {
    final app = DeskApp(tester)..server.refusesPost(_sell, 403, 'FORBIDDEN');
    app.server.api.adapter.instead(_create).post({'userId': kMemberId, 'memberNumber': '1043'});
    await app.open(RoutePaths.addMember);
    await app.typeMember(tester);
    await app.pickCoach(tester);
    await app.addMember();
    // The reason is in the window, beside what was picked: an empty window opened with none.
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text(_forbidden)), findsOneWidget);
    expect(tester.widget<TextFormField>(find.descendant(of: find.byType(AlertDialog), matching: find.byKey(const ValueKey('assign-sessions')))).controller!.text, '٨');

    await app.tapText('إلغاء');
    await app.tapText('تم');
    expect(app.address, _profile);
    await app.close();
  });
}

void _existingTests() {
  Future<DeskApp> takenPhone(WidgetTester tester, {required bool alreadyHere}) async {
    final app = DeskApp(tester)
      ..server.refusesPost(_create, 409, 'User.Phone.AlreadyExists')
      ..server.accepts(_sell);
    app.server.answersGet(ApiEndpoints.identityStaffLookupUser, {
      'userId': kMemberId,
      'firstName': 'منى',
      'lastName': 'علي',
      'email': 'mona@gym.eg',
      'isAlreadyMemberOfThisGym': alreadyHere,
    });
    app.server.api.adapter.instead(ApiEndpoints.identityStaffLinkExisting).post({'memberNumber': '77'});
    await app.open(RoutePaths.addMember);
    await app.typeMember(tester);
    await app.pickCoach(tester);
    await app.addMember();
    return app;
  }

  testWidgets('a phone of a member who is already in this gym: said by name, nothing is sold, and their page is offered', (tester) async {
    final app = await takenPhone(tester, alreadyHere: true);

    expect(find.textContaining('متسجل باسم منى علي'), findsOneWidget);
    await app.tap(find.byKey(const ValueKey('open-member')));
    expect(app.address, _profile);
    expect(app.server.writes, ['POST $_create']);
    await app.close();
  });
  _newMemberSaleTests();

  testWidgets('a phone of a member of another gym: added only after a yes, with the sessions picked', (tester) async {
    final app = await takenPhone(tester, alreadyHere: false);
    await app.tapText('إلغاء');
    expect(app.server.writes, ['POST $_create'], reason: 'they said no');

    await app.addMember();
    await app.tap(find.widgetWithText(FilledButton, 'إضافة'));
    expect(app.sent('POST', ApiEndpoints.identityStaffLinkExisting), [{'phone': '01012345678'}]);
    expect(app.sent('POST', _sell).single!['memberId'], kMemberId);
    expect(find.text('77'), findsOneWidget);
    await app.close();
  });
}

void _newMemberSaleTests() {
  // The server made the member and the answer was lost: pressing again said "already a member" for
  // ever, and the coach, the sessions and the 960 in the form were never saved.
  testWidgets('the member was made but the answer was lost: pressing again goes on with the sale', (tester) async {
    final app = DeskApp(tester)..server.accepts(_sell);
    app.server.api.adapter.instead(_create).postWith((_) => app.server.api.adapter.error(503));
    app.server
      ..answersGet(ApiEndpoints.identityStaffLookupUser, {'userId': kMemberId, 'firstName': 'نور', 'lastName': 'حسن', 'isAlreadyMemberOfThisGym': true})
      ..answersGet(ApiEndpoints.sessionPackages, <Object>[]);
    await app.open(RoutePaths.addMember);
    await app.typeMember(tester);
    await app.pickCoach(tester);
    await app.addMember();

    app.server.api.adapter.instead(_create).postWith((_) => app.server.api.adapter.error(409, code: 'User.Phone.AlreadyExists'));
    await app.messageGone();
    await app.addMember();

    expect(app.sent('POST', _sell).single, containsPair('totalPrice', 960));
    expect(app.address, _profile, reason: 'nobody saw their password: a new one is given from their page');
    await app.close();
  });

  testWidgets("a new member is sold one of the gym's own packages, with a part of its price", (tester) async {
    final app = DeskApp(tester)..server.accepts(ApiEndpoints.assignPackage);
    app.server.api.adapter.instead(_create).post({'userId': 'new-1', 'memberNumber': '1043'});
    app.server.answersGet(ApiEndpoints.sessionPackages, <Object>[]);
    await app.open(RoutePaths.addMember);
    await app.typeMember(tester);
    await app.tap(find.byKey(const ValueKey('assign-trainer')));
    await app.tapText('عمر سعيد');
    await app.tap(find.byKey(const ValueKey('assign-template')));
    await app.tapText('باقة الصيف · 1,800 ج.م');
    await app.tap(find.byKey(const ValueKey('paid-part')));
    await tester.enterText(find.byKey(const ValueKey('received-amount')), '٨٠٠');
    await app.addMember();

    expect(app.sent('POST', ApiEndpoints.assignPackage).single, {
      'gymId': kGymId,
      'memberId': 'new-1',
      'trainerId': kCoachId,
      'templateId': 'tpl-1',
      'paymentMethod': 'Cash',
      'paidAmount': 800,
    });
    await app.close();
  });

  // A forgotten price gave the sessions away, and the money page never showed it.
  testWidgets('an empty price asks once whether the sessions are a gift', (tester) async {
    final app = DeskApp(tester)..server.accepts(_sell);
    app.server.api.adapter.instead(_create).post({'userId': 'new-1', 'memberNumber': '1043'});
    app.server.answersGet(ApiEndpoints.sessionPackages, <Object>[]);
    await app.open(RoutePaths.addMember);
    await app.typeMember(tester);
    await app.pickCoach(tester, price: '');
    await app.addMember();
    await app.tapText('أكتب السعر');
    expect(app.server.writes, isEmpty, reason: 'they forgot the price: nobody was added yet');

    await app.addMember();
    await app.tap(find.byKey(const ValueKey('confirm-gift')));
    expect(app.sent('POST', _sell).single!.keys, isNot(contains('totalPrice')));
    await app.close();
  });
}

void _coachTests() {
  testWidgets('a coach added in the middle of adding a member is picked for them', (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(ApiEndpoints.gymTrainers(kGym), [{...coachJson(app.words), 'status': 'Pending'}]);
    app.server.api.adapter
      ..instead(ApiEndpoints.identityStaffCreateTrainer).post({'userId': 'coach-2', 'initialPassword': 'first-pass'})
      ..instead(ApiEndpoints.gymTrainers(kGym)).post(null);
    await app.open(RoutePaths.addMember);
    expect(app.enabled(find.widgetWithText(AppButton, 'إضافة العضو')), isFalse, reason: 'no coach to give them to');
    await app.tapText('إضافة مدرب');
    for (final (i, text) in ['طارق', 'فهمي', '01011122233', 'tarek@gym.eg'].indexed) {
      await tester.enterText(find.byType(TextFormField).at(i), text);
    }
    app.server.api.adapter.instead(ApiEndpoints.gymTrainers(kGym)).get([
      {...coachJson(app.words), 'trainerId': 'coach-2', 'firstName': 'طارق', 'lastName': 'فهمي'},
    ]);
    await app.tapText('إضافة المدرب');
    await app.tapText('تم');

    expect(app.address, RoutePaths.addMember);
    expect(find.descendant(of: find.byKey(const ValueKey('assign-trainer')), matching: find.text('طارق فهمي')), findsOneWidget);
    await app.close();
  });

  testWidgets('sessions with a price are sold with it and how it was paid; a free trial has neither', (tester) async {
    for (final trial in [false, true]) {
      final app = DeskApp(tester)
        ..server.answersGet(ApiEndpoints.sessionPackages, <Object>[])
        ..server.accepts(_sell);
      await app.open(_profile);
      await app.tapText('بيع باقة');
      if (trial) {
        await app.pickSale(tester, what: const ValueKey('sell-trial'), sessions: '3');
      } else {
        await app.pickSale(tester, what: const ValueKey('sell-another-size'), sessions: '3', price: '٤٥٠');
        await app.tap(find.byKey(const ValueKey('paid-by')));
        await app.tapText('محفظة الكترونية / انستاباي');
      }
      await app.sell();

      final sold = app.sent('POST', _sell).single!;
      expect({for (final key in ['sessionCount', 'isTrial', 'totalPrice', 'paymentMethod']) if (sold.containsKey(key)) key: sold[key]},
          trial ? {'sessionCount': 3, 'isTrial': true} : {'sessionCount': 3, 'totalPrice': 450.0, 'paymentMethod': 'Online'});
      expect(app.address, _profile);
      await app.close();
    }
  });

  testWidgets('selling to somebody who still owes says how much', (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(ApiEndpoints.sessionPackages, [{...packageJson(app.words), 'paidAmount': 500, 'moneyState': 'PartPaid'}]);
    await app.open(_profile);
    await app.tapText('بيع باقة');
    expect(find.textContaining('فاضل 1,300 ج.م ما اتدفعوش'), findsOneWidget);
    await app.close();
  });
}

void _profileTests() {
  testWidgets('freezing asks first, says it is done and then offers the opposite', (tester) async {
    final app = DeskApp(tester)..server.accepts(_freeze);
    await app.open(_profile);
    await app.tapText('تجميد');
    expect(find.text('هل تريد تجميد عضوية هذا العضو؟'), findsOneWidget);
    await app.tapText('إلغاء');
    expect(app.server.writes, isEmpty);

    app.server.api.adapter.instead(_member).get({...memberJson(app.words), 'isFrozen': true});
    await app.tapText('تجميد');
    await app.tap(find.widgetWithText(TextButton, 'تجميد'));
    expect(app.server.writes, ['POST $_freeze']);
    expect(find.text('تم التجميد'), findsOneWidget);
    expect(find.text('مجمد'), findsOneWidget);
    expect(find.text('إلغاء التجميد'), findsOneWidget);
    await app.close();
  });

  testWidgets('a refused freeze or removal says why, and the member stays', (tester) async {
    final app = DeskApp(tester, role: 'owner')..server.refusesPost(_freeze, 403, 'FORBIDDEN');
    app.server.api.adapter.onDelete(_member, respond: (_) => app.server.api.adapter.error(403, code: 'FORBIDDEN'));
    await app.open(_profile);
    for (final (button, yes) in const [('تجميد', 'تجميد'), ('حذف العضو', 'حذف')]) {
      await app.tapText(button);
      await app.tap(find.widgetWithText(TextButton, yes));
      expect(find.text(_forbidden), findsOneWidget, reason: button);
      await app.messageGone();
    }
    expect(app.server.writes, ['POST $_freeze', 'DELETE $_member']);
    expect(app.address, _profile);
    await app.close();
  });

  testWidgets('a removed member is gone from the list the desk comes back to', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server.api.adapter.onDelete(_member, respond: (_) => app.server.api.adapter.noContent());
    await app.open(RoutePaths.members);
    await app.tapText('منى علي');
    app.server.api.adapter.instead(_members).get(<Object>[]);
    await app.tapText('حذف العضو');
    await app.tap(find.widgetWithText(TextButton, 'حذف'));

    expect(app.address, RoutePaths.members);
    expect(find.text('منى علي'), findsNothing);
    expect(find.text('تم حذف العضو'), findsOneWidget);
    await app.close();
  });
}

void _listTests() {
  testWidgets('the search box and the chips ask the server, together, and "All" takes the status off', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.members);
    Set<String> lit() => {for (final chip in tester.widgetList<FilterChip>(find.byType(FilterChip))) if (chip.selected) (chip.label as Text).data!};
    expect([app.asked, lit()], [{'page': '1'}, {'الكل'}]);

    await app.tap(find.widgetWithText(FilterChip, 'مجمد'));
    expect([app.asked, lit()], [{'page': '1', 'status': 'frozen'}, {'مجمد'}]);
    app.server.api.adapter.instead(_members).get(<Object>[]);
    await tester.enterText(find.byType(TextField).first, ' منى ');
    await tester.pump(const Duration(milliseconds: 500));
    await app.tap(find.widgetWithText(FilterChip, 'نشط'));
    expect([app.asked, lit()], [{'page': '1', 'status': 'active', 'search': 'منى'}, {'نشط'}]);
    expect(find.text('لا توجد نتائج'), findsOneWidget, reason: 'nobody matches; the gym is not empty');

    await app.tap(find.widgetWithText(FilterChip, 'الكل'));
    expect(app.asked, {'page': '1', 'search': 'منى'});
    expect(find.text('لا توجد نتائج'), findsOneWidget);
    await app.close();
  });

  testWidgets('a gym with no members yet offers to add the first', (tester) async {
    final app = DeskApp(tester)..server.answersGet(_members, <Object>[]);
    await app.open(RoutePaths.members);
    expect(find.text('لا يوجد أعضاء'), findsOneWidget);
    await app.tapText('إضافة عضو');
    expect(app.address, RoutePaths.addMember);
    await app.close();
  });

  testWidgets('"load more" shows the next members under the first', (tester) async {
    final app = DeskApp(tester);
    final api = app.server.api.adapter;
    api.onGet(_members, respond: (request) {
      final page = int.parse(request.q('page')!);
      return api.ok(
        [
          {...memberJson(app.words), 'memberId': 'm-$page', 'firstName': 'عضو', 'lastName': '$page'},
        ],
        meta: {'totalCount': 21, 'pageSize': 20, 'currentPage': page, 'totalPages': 2},
      );
    });
    await app.open(RoutePaths.members);
    expect(find.text('عضو 2'), findsNothing);
    await app.tapText('عرض المزيد');

    expect(find.text('عضو 1'), findsOneWidget);
    expect(find.text('عضو 2'), findsOneWidget);
    expect(find.text('عرض المزيد'), findsNothing);
    await app.close();
  });
}
