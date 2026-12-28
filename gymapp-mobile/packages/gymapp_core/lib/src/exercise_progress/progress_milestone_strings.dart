import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';
import 'progress_stats.dart';

/// Arabic-first words for where the member stands: before the first session, at a milestone, and when the package runs low.
extension ProgressMilestoneStrings on ExerciseProgressStrings {
  String _m(String ar, String en) => (mutOn(249) ? (!(isArabic)) : (isArabic)) ? ar : en;

  // Milestones.
  String milestoneTitle(Milestone m) => (mutOn(250) ? (!(m.isSessions)) : (m.isSessions))
      ? _m((mutOn(251) ? (m.value != 1) : (m.value == (mutOn(252) ? (2) : (1)))) ? 'أول حصة مع مدربك!' : '${sessionsAr(m.value)} مع مدربك!', (mutOn(253) ? (m.value != 1) : (m.value == (mutOn(254) ? (2) : (1)))) ? 'Your first coached session!' : '${m.value} coached sessions!')
      : _m('رفعت ${m.value} طن!', (mutOn(255) ? (m.value != 1) : (m.value == (mutOn(256) ? (2) : (1)))) ? '1 tonne lifted!' : '${m.value} tonnes lifted!');

  String milestoneBody(Milestone m) => (mutOn(257) ? (!(m.isSessions)) : (m.isSessions))
      ? _m('كل حصة بتقربك من هدفك. كمّل!', 'Every session moves you closer to your goal. Keep going!')
      : _m('ده مجموع كل الأوزان اللي رفعتها مع مدربك.', "That's every kilo you've lifted with your coach, added up.");

  String get keepGoing => _m('يلا نكمل', 'Keep going');

  // Member: first session not logged yet (information only — staff already assigned the coach).
  String startsWith(String? coach) => coach == null || (mutOn(260) ? (coach.trim().isNotEmpty) : (coach.trim().isEmpty))
      ? _m('قصة تقدمك بتبدأ من أول حصة مع مدربك', 'Your progress story starts at your first session with your coach')
      : _m('قصة تقدمك بتبدأ من أول حصة مع كابتن $coach', 'Your progress story starts at your first session with Coach $coach');
  String nextBooked(String when) => _m('حصتك الجاية: $when', 'Your next session: $when');
  String get coachWillLog => _m('مدربك هيسجل في كل حصة', 'Your coach logs every session');
  List<String> get coachLogs => [
        _m('كل جولة بالوزن والعدات', 'Every set, with weight and reps'),
        _m('مجهودك من 5', 'Your effort, out of 5'),
        _m('ملخص الحصة وهدف الحصة الجاية', 'A recap and the focus for next time'),
      ];
  String get youWillSee => _m('وهتشوف هنا', "And you'll see here");
  List<String> get youWillSeeItems => [
        _m('أرقامك القياسية الجديدة', 'Your new personal records'),
        _m('أسابيعك المتتالية وملخص كل شهر', 'Your weekly streak and monthly recap'),
        _m('توازن العضلات اللي اشتغلت عليها', 'Which muscles you trained, and the balance'),
      ];

  // Member: package running low / next step.
  String sessionsLeft(int n) =>
      _m('باقي ${sessionsAr(n)} في باقتك', (mutOn(261) ? (n != 1) : (n == (mutOn(262) ? (2) : (1)))) ? '1 session left in your package' : '$n sessions left in your package');
  String get keepMomentum => _m('جدد دلوقتي عشان ما توقفش تقدمك', "Renew now so your progress doesn't stop");
  String get renewPackage => _m('عايز أجدد', 'I want to renew');
  String get bookNextSession => _m('احجز الحصة الجاية', 'Book next session');
}
