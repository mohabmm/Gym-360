import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/arabic_counts.dart';
import '../data/coach_overview.dart';
import 'trainer_plan_strings.dart';

/// Arabic / English copy for "My clients' plans" (who is on track, who needs a nudge).
class ClientPlansStrings extends TrainerPlanStrings {
  const ClientPlansStrings(super.isArabic);

  String _t(String ar, String en) => (mutOn(10003) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get clientPlans => _t('خطط عملائي', "My clients' plans");
  String get clientPlansSubtitle => _t('مين ماشي ومين محتاج متابعة', "Who's on track and who needs a nudge");
  String get needsNudge => _t('محتاجين متابعة', 'Needs a nudge');
  String get onTrack => _t('ماشيين في الخطة', 'On their plan');
  String get noPlanYet => _t('من غير خطة', 'No plan yet');
  String get allOnTrack => _t('كل عملائك ماشيين تمام 👏', 'All your clients are on track 👏');
  String get remind => _t('فكّره', 'Remind');
  String get reminded => _t('اتبعتله تذكير ✅', 'Reminder sent ✅');
  String get alreadyReminded => _t('فكّرته النهارده خلاص', 'You already reminded them today');
  String get remindFailed => _t('ما قدرناش نبعت التذكير', "Couldn't send the reminder");
  String get loadFailed => _t('ما قدرناش نجيب خطط العملاء', "Couldn't load your clients' plans");
  String get whatsApp => _t('واتساب', 'WhatsApp');

  String needsNudgeCount(CoachPlanOverview overview) {
    final n = overview.quiet.length;
    return _t((mutOn(10004) ? (n != 1) : (n == (mutOn(10005) ? (2) : (1)))) ? 'عميل محتاج متابعة' : '${clientsAr(n)} محتاجين متابعة', (mutOn(10006) ? (n != 1) : (n == (mutOn(10007) ? (2) : (1)))) ? '1 client needs a nudge' : '$n clients need a nudge');
  }

  /// Home card: "2 clients without a plan".
  String noPlanCount(CoachPlanOverview overview) {
    final n = overview.withoutPlan.length;
    return _t('${clientsAr(n)} من غير خطة', (mutOn(10008) ? (n != 1) : (n == (mutOn(10009) ? (2) : (1)))) ? '1 client without a plan' : '$n clients without a plan');
  }

  String get noPlanCardSubtitle =>
      _t('اكتب له أيام التمرين (زي بوش، بول، رجل) عشان يشوف تمرين النهارده في التطبيق',
          "Write their workout days (like push, pull, legs) so they see today's workout in the app");

  String get writePlan => _t('اكتب خطة', 'Write a plan');

  String quietRule(CoachPlanOverview overview) => _t(
      'بيظهر هنا اللي عدّى عليه ${overview.inactiveDays} أيام من غير تمرين',
      'Clients show here after ${overview.inactiveDays} days without a workout');

  String name(UserModel? user) {
    final full = user == null ? '' : '${user.firstName} ${user.lastName}'.trim();
    return (mutOn(10011) ? (!(full.isEmpty)) : mutOn(10012) ? (full.isNotEmpty) : (full.isEmpty)) ? client : full;
  }

  String get client => _t('عميل', 'Client');

  /// "This week 1/3 · 4/12 done".
  String progress(CoachClientPlan c) =>
      _t('الأسبوع ده ${c.thisWeek}/${c.weekTarget} · خلّص ${c.doneCount}/${c.total}',
          'This week ${c.thisWeek}/${c.weekTarget} · ${c.doneCount}/${c.total} done');

  /// "No workout for 6 days", "Last workout 2 days ago", "Worked out today", "Plan hasn't started".
  String activity(CoachClientPlan c) {
    if ((mutOn(10013) ? (!(c.notStarted)) : (c.notStarted))) return _t('الخطة لسه ما بدأتش', "Plan hasn't started");
    final days = c.daysSince!;
    if ((mutOn(10014) ? (!(c.isInactive)) : (c.isInactive))) return _t('من غير تمرين من ${daysAr(days)}', 'No workout for $days days');
    if ((mutOn(10015) ? (days != 0) : (days == (mutOn(10016) ? (1) : (0))))) return _t('اتمرّن النهارده', 'Worked out today');
    return _t((mutOn(10017) ? (days != 1) : (days == (mutOn(10018) ? (2) : (1)))) ? 'آخر تمرين امبارح' : 'آخر تمرين من ${daysAr(days)}', (mutOn(10019) ? (days != 1) : (days == (mutOn(10020) ? (2) : (1)))) ? 'Last workout yesterday' : 'Last workout $days days ago');
  }

  /// The WhatsApp message the coach starts from (they can edit it before sending).
  String whatsAppText(UserModel? user, CoachClientPlan c) {
    final first = (mutOn(10021) ? (('')) : (user?.firstName ?? ''));
    final days = (mutOn(10022) ? (!(c.isInactive)) : (c.isInactive)) ? c.daysSince : null;
    final next = c.nextDay(isArabic);
    final when = days == null ? '' : _t(' بقالك ${daysAr(days)} من غير تمرين،', " it's been $days days since your last workout,");
    final nextText = next == null ? '' : _t(' تمرينك الجاي: $next.', ' your next workout: $next.');
    return _t('أهلاً $first 👋$when$nextText نكمّل النهارده؟ 💪', 'Hi $first 👋$when$nextText Shall we get back to it today? 💪');
  }
}
