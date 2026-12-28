import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/first_login.dart';
import 'package:gymapp_gym/core/router.dart';

import '../helpers/desk_app.dart';
import '../helpers/desk_jobs.dart' show settle;
import '../helpers/gym_answers.dart';
import '../integration/helpers/test_api_client.dart';

const _serverDown = 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.';

/// One form of the desk: where it is, how it is filled in on an Arabic keyboard, and what
/// the server must get.
class _Form {
  final String page;
  final String parent;
  final String method;
  final String path;
  final Future<void> Function(WidgetTester tester, DeskApp app) fill;
  final Map<String, Object?> body;

  /// The form shows a login to pass on before it closes.
  final bool endsWithLogin;

  const _Form(this.page, this.parent, this.path, this.fill, this.body, {this.method = 'POST', this.endsWithLogin = false});
}

/// Types [texts] into the form's fields in order; null leaves a field as it is.
Future<void> _type(WidgetTester tester, List<String?> texts) async {
  for (final (i, text) in texts.indexed) {
    if (text != null) await tester.enterText(find.byType(TextFormField).at(i), text);
  }
}

final _forms = <String, _Form>{
  'the changes to a member': _Form(
    '/members/$kMemberId/edit',
    '/members/$kMemberId',
    ApiEndpoints.gymMemberById(kGym, const MemberId(kMemberId)),
    (tester, _) => _type(tester, [' منى ', 'سالم', '٠١٠ ١١١ ٢٢٢٣٣']),
    const {'firstName': 'منى', 'lastName': 'سالم', 'name': 'منى سالم', 'phone': '01011122233'},
    method: 'PUT',
  ),
  'a new coach': _Form(
    RoutePaths.addTrainer,
    RoutePaths.trainers,
    ApiEndpoints.identityStaffCreateTrainer,
    (tester, _) => _type(tester, ['طارق', 'فهمي', '٠١٠١١١٢٢٢٣٣', 'tarek@gym.eg']),
    const {'firstName': 'طارق', 'lastName': 'فهمي', 'phone': '01011122233', 'email': 'tarek@gym.eg'},
    endsWithLogin: true,
  ),
  'a new staff member': _Form(
    RoutePaths.addStaff,
    RoutePaths.staff,
    ApiEndpoints.gymStaffCreate(kGym),
    (tester, _) => _type(tester, ['هبة', 'سمير', 'heba@gym.eg', '٠١٠١١١٢٢٢٣٣']),
    const {
      'firstName': 'هبة',
      'lastName': 'سمير',
      'email': 'heba@gym.eg',
      'phone': '01011122233',
      'staffSubRole': 'receptionist',
    },
    endsWithLogin: true,
  ),
  'a new class': _Form(
    RoutePaths.createClass,
    RoutePaths.classes,
    ApiEndpoints.gymClasses(kGym),
    (tester, app) async {
      await _type(tester, ['يوجا', '١٥']);
      await app.tap(find.byType(DropdownButtonFormField<String>));
      await app.tapText('عمر سعيد');
      await app.tap(find.byKey(const Key('class_day')));
      await app.tapText('الجمعة');
    },
    const {
      'name': 'يوجا',
      'description': '',
      'trainerId': kCoachId,
      'schedule': {'dayOfWeek': 5, 'startTime': '18:00:00', 'durationMinutes': 60, 'isRecurring': true},
      'capacity': 15,
      'waitlistEnabled': false,
    },
  ),
  'an announcement': _Form(
    RoutePaths.createAnnouncement,
    RoutePaths.announcements,
    ApiEndpoints.gymAnnouncements(kGym),
    (tester, app) async {
      await _type(tester, ['الجمعة إجازة', ' الجيم قافل الجمعة ']);
      await app.tapText('الجدول');
      await app.tap(find.widgetWithText(ChoiceChip, 'الأعضاء'));
    },
    const {
      'title': 'الجمعة إجازة',
      'content': 'الجيم قافل الجمعة',
      'category': 'schedule',
      'targetAudience': 'Members',
      'createdBy': kDeskId,
    },
  ),
};

const _firstPassword = 'first-pass';

extension on DeskApp {
  Future<void> send() => tap(find.byType(AppButton));

  void answers(String method, String path, {int? refusal}) {
    final api = server.api.adapter;
    final answer = api.instead(path);
    final write = method == 'PUT' ? answer.putWith : answer.postWith;
    write((_) => refusal == null
        ? api.ok(const {'userId': 'new-1', 'initialPassword': _firstPassword})
        : api.error(refusal, code: 'REFUSED'));
  }
}

void main() {
  useDeskPhone();
  for (final MapEntry(key: what, value: form) in _forms.entries) {
    _refusedThenSaved(what, form);
    _backWaits(what, form);
  }
  _loginTests();
  _blankTests();
}

void _refusedThenSaved(String what, _Form form) {
  testWidgets('$what: refused, the desk is told and nothing typed is lost; sent again it is saved and the list is read again', (tester) async {
    final app = DeskApp(tester, role: 'owner')..answers(form.method, form.path, refusal: 500);
    app.answers('POST', ApiEndpoints.gymTrainers(kGym));
    await app.open(form.parent);
    await app.push(form.page);
    await form.fill(tester, app);
    await app.send();
    expect(find.text(_serverDown), findsOneWidget);
    expect(app.address, form.page);

    app.answers(form.method, form.path);
    await app.messageGone();
    await app.send();
    if (form.endsWithLogin) await app.tapText('تم');

    expect(app.sent(form.method, form.path), [form.body, form.body]);
    expect(app.address, form.parent);
    await app.close();
  });
}

void _backWaits(String what, _Form form) {
  // Leaving in the middle hid a refusal: the desk believed it was saved.
  testWidgets('$what: Back waits for the answer', (tester) async {
    final app = DeskApp(tester, role: 'owner')..answers(form.method, form.path, refusal: 500);
    await app.open(form.parent);
    await app.push(form.page);
    await form.fill(tester, app);
    final held = app.hold(form.method);
    await app.send();
    await app.back();
    expect(app.address, form.page);
    expect(app.enabled(find.byType(AppButton)), isFalse, reason: 'one press, one answer');

    held.release();
    await tester.pumpAndSettle();
    expect(find.text(_serverDown), findsOneWidget);
    await app.back();
    expect(app.address, form.parent);
    await app.close();
  });
}

void _loginTests() {
  // One tap beside the window closed it before the password was passed on.
  testWidgets("a new staff member's password stays on screen until the desk says it is done, and can be copied", (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    final form = _forms['a new staff member']!;
    final app = DeskApp(tester, role: 'owner')..answers(form.method, form.path);
    await app.open(form.page);
    await form.fill(tester, app);
    await app.send();
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(find.text('كلمة المرور: $_firstPassword'), findsOneWidget);
    await app.tapText('نسخ');
    expect(copied, allOf(contains('heba@gym.eg'), contains(_firstPassword), contains(LoginApp.staff.link)));
    await app.close();
  });

  // The account was made and adding it to the gym failed: the second try said the coach
  // "already has an account and signs in with their own password", which nobody knew.
  testWidgets('a coach whose adding half worked: the desk still gets their first password, then hears what failed', (tester) async {
    final form = _forms['a new coach']!;
    final app = DeskApp(tester, role: 'owner')
      ..answers('POST', form.path)
      ..answers('POST', ApiEndpoints.gymTrainers(kGym), refusal: 500);
    await app.open(form.page);
    await form.fill(tester, app);
    await app.send();
    expect(find.textContaining(_firstPassword), findsOneWidget);
    expect(find.text(_serverDown), findsNothing);

    await app.tapText('تم');
    expect(find.text(_serverDown), findsOneWidget);
    expect(app.sent('POST', form.path), hasLength(1));
    await app.close();
  });

  testWidgets('a coach who had an account is told to use their own password; one already here is said to be', (tester) async {
    final form = _forms['a new coach']!;
    final app = DeskApp(tester, role: 'owner');
    app.server.api.adapter
      ..instead(form.path).post({'userId': 'new-1', 'initialPassword': null})
      ..onPost(ApiEndpoints.gymTrainers(kGym),
          respond: (_) => app.server.api.adapter.error(409, message: 'The trainer is already added to this gym.'));
    await app.open(form.page);
    await form.fill(tester, app);
    await app.send();
    expect(find.text('هذا المدرب مضاف بالفعل إلى الجيم.'), findsOneWidget);

    app.answers('POST', ApiEndpoints.gymTrainers(kGym));
    await app.messageGone();
    await app.send();
    expect(find.textContaining('عنده حساب من قبل'), findsOneWidget);
    expect(find.text('tarek@gym.eg'), findsWidgets);
    expect(find.textContaining(_firstPassword), findsNothing);
    await app.close();
  });
}

void _blankTests() {
  testWidgets('an announcement of only spaces is not sent to anyone', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.open(RoutePaths.createAnnouncement);
    await _type(tester, ['  ', ' ']);
    await app.send();

    expect(find.text('مطلوب'), findsNWidgets(2));
    expect(app.server.writes, isEmpty);
    await app.close();
  });
}
