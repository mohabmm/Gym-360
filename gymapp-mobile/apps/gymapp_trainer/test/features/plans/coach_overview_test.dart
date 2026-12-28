import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/plans/data/coach_overview.dart';
import 'package:gymapp_trainer/features/plans/presentation/client_plans_strings.dart';

/// "My clients' plans": who trained, who went quiet, and what the coach writes to them.
const _ar = ClientPlansStrings(true);
const _en = ClientPlansStrings(false);
const _mona = UserModel(id: 'm', email: 'm@test.local', firstName: 'منى', lastName: 'علي', role: 'Member');

CoachClientPlan _client(Map<String, dynamic> json) => CoachClientPlan.fromJson({'traineeId': 'm', 'planId': 'p', ...json});

void main() {
  _activityTests();
  _nameAndMessageTests();
  _phoneTests();
}

void _activityTests() {
  final said = <String, (Map<String, dynamic>, String)>{
    'a plan that starts next week': ({'daysSince': null}, 'الخطة لسه ما بدأتش'),
    'a plan given two days ago, no workout yet': ({'daysSince': 2}, 'الخطة لسه ما بدأتش'),
    'a plan given a week ago that was never opened': ({'daysSince': 7, 'isInactive': true}, 'من غير تمرين من 7 أيام'),
    'a workout today': ({'daysSince': 0, 'lastWorkoutOn': '2026-12-27'}, 'اتمرّن النهارده'),
    'a workout yesterday': ({'daysSince': 1, 'lastWorkoutOn': '2026-12-26'}, 'آخر تمرين امبارح'),
  };
  for (final MapEntry(key: what, value: (json, text)) in said.entries) {
    test('$what reads «$text»', () => expect(_ar.activity(_client(json)), text));
  }

  test("the client's numbers are the server's, and a missing one is 0", () {
    final client = _client({'thisWeek': 1, 'weekTarget': 3, 'doneCount': 4, 'total': 12});

    expect(_en.progress(client), 'This week 1/3 · 4/12 done');
    expect(_en.progress(_client(const {})), 'This week 0/0 · 0/0 done');
  });

  test('the card on Home counts the quiet clients and the ones without a plan apart', () {
    final overview = CoachPlanOverview.fromJson({
      'inactiveDays': 3,
      'clients': [
        {'traineeId': 'a', 'planId': 'p', 'isInactive': true},
        {'traineeId': 'b', 'planId': 'p'},
        {'traineeId': 'c'},
        {'traineeId': 'd'},
      ],
    });

    expect((_en.needsNudgeCount(overview), _en.noPlanCount(overview)), ('1 client needs a nudge', '2 clients without a plan'));
    expect((_ar.needsNudgeCount(overview), _ar.noPlanCount(overview)), ('عميل محتاج متابعة', 'عميلين من غير خطة'));
    expect(_ar.quietRule(overview), contains('3 أيام'));
  });
}

void _nameAndMessageTests() {
  test("plan and day names are in the coach's language, or as written when there is no other", () {
    final both = _client({'planName': 'Push', 'planNameAr': 'دفع', 'nextDayTitle': 'Legs', 'nextDayTitleAr': 'رجل'});
    expect((both.planDisplayName(true), both.planDisplayName(false)), ('دفع', 'Push'));
    expect((both.nextDay(true), both.nextDay(false)), ('رجل', 'Legs'));

    for (final missing in [null, '']) {
      final one = _client({'planName': 'Push', 'planNameAr': missing, 'nextDayTitle': 'Legs', 'nextDayTitleAr': missing});
      expect((one.planDisplayName(true), one.nextDay(true)), ('Push', 'Legs'));
    }
  });

  // A member trains with the coach, never alone from the app.
  test('a client without a plan is about the next session together, not a workout to do today', () {
    expect(_ar.noPlanCardSubtitle, contains('هتعملوا إيه سوا الحصة الجاية'));
    expect(_en.noPlanCardSubtitle, contains('your next session together'));
  });

  test('the WhatsApp message greets the client by name and says how long only when they went quiet', () {
    final quiet = _client({'daysSince': 6, 'isInactive': true, 'nextDayTitle': 'رجل'});
    expect(_ar.whatsAppText(_mona, quiet), 'أهلاً منى 👋 بقالك 6 أيام من غير تمرين، تمرينك الجاي: رجل. نكمّل سوا الحصة الجاية؟ 💪');

    final active = _client({'daysSince': 1, 'lastWorkoutOn': '2026-12-26'});
    expect(_ar.whatsAppText(_mona, active), 'أهلاً منى 👋 نكمّل سوا الحصة الجاية؟ 💪');
  });

  test('a client whose name is not loaded is called «عميل», never an empty line', () {
    expect((_ar.name(null), _ar.name(_mona)), ('عميل', 'منى علي'));
    expect(_ar.name(_mona.copyWith(firstName: '', lastName: '')), 'عميل');
  });
}

void _phoneTests() {
  test('a number WhatsApp would not find gets no WhatsApp button', () {
    const usable = {'01012345678': true, '1012345678': true, '101234567': false, '21012345678': false, '20101': false, '': false};
    expect({for (final phone in usable.keys) phone: whatsAppLink(phone, 'hi') != null}, usable);
  });
}
