import 'package:intl/intl.dart';

import 'goal_roadmap.dart';
import 'goal_roadmap_strings.dart';

String _kg(double kg) => kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : kg.toStringAsFixed(1);

/// How far the member's target is: its weight and the kilos still to go, each unknown until both are weighed.
class WayToGo {
  final double? targetKg;
  final double? _toGo;

  const WayToGo({this.targetKg, double? toGo}) : _toGo = toGo;

  String? get target => targetKg == null ? null : _kg(targetKg!);

  /// "8"; null when it is not known or already reached: never "lose 0 kg".
  String? get kilos => (_toGo ?? 0) <= 0 ? null : _kg(_toGo!);

  /// Further than what is expected by the date.
  bool isBeyond(GoalRoadmap roadmap) => (_toGo ?? 0) > (roadmap.expected?.maxKg ?? double.infinity);
}

extension ExpectedRange on ExpectedResult {
  /// "7 – 11"
  String get range => minKg == maxKg ? _kg(maxKg) : '${_kg(minKg)} – ${_kg(maxKg)}';
}

/// Who the member trains with, as the estimates name them.
class Estimator {
  final String? name;

  const Estimator(this.name);

  String _in(GoalRoadmapStrings s) {
    final known = name != null && name!.isNotEmpty;
    if (s.isArabic) return known ? 'كابتن $name' : 'الكابتن';
    return known ? 'Coach $name' : 'Your coach';
  }
}

/// What is expected by the date, in the coach's words or by the app's own safe rate.
extension CoachEstimate on GoalRoadmapStrings {
  /// "تقدير كابتن أحمد يوم 20 ديسمبر: نزول 7 – 11 كجم لحد 13 مارس": their numbers and their date,
  /// never counted again. The app's own estimate is for the weeks left on [roadmap].
  String expected(GoalRoadmap roadmap, Estimator coach) {
    final result = roadmap.expected!;
    if (result.fromCoach) return _coachSaid(result, coach);
    final (verb, weeks) = (_change(result), roadmap.weeksLeft);
    return isArabic
        ? 'تقدير تلقائي بمعدل آمن: $verb ${result.range} كجم في ${GoalRoadmapStrings.weeksAr(weeks)}'
        : 'Automatic estimate at a safe rate: ${result.range} kg $verb in $weeks weeks';
  }

  /// The member changed the goal or date: the coach's words stand as they were, about the old one.
  String beforeTheChange(ExpectedResult result, Estimator coach) => isArabic
      ? '${_coachSaid(result, coach)}. ده كان قبل ما هدفك يتغيّر، والتغيير وصل للكابتن: اسأله عن تقديره الجديد.'
      : '${_coachSaid(result, coach)}. That was before your goal changed. Your coach was told: ask them for a new one.';

  String _coachSaid(ExpectedResult result, Estimator coach) {
    final (said, by) = (result.saidOn, result.forDate);
    if (isArabic) {
      final on = said == null ? '' : ' يوم ${_day(said)}';
      return 'تقدير ${coach._in(this)}$on: ${_change(result)} ${result.range} كجم${by == null ? '' : ' لحد ${_day(by)}'}';
    }
    final on = said == null ? '' : ' on ${_day(said)}';
    return "${coach._in(this)}'s estimate$on: ${result.range} kg ${_change(result)}${by == null ? '' : ' by ${_day(by)}'}";
  }

  String _change(ExpectedResult result) => isArabic ? (result.isGain ? 'زيادة' : 'نزول') : (result.isGain ? 'gain' : 'loss');

  String _day(DateTime day) => DateFormat('d MMMM', isArabic ? 'ar' : 'en').format(day.toLocal());
}
