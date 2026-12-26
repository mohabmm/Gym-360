import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

/// One client in the coach's plan overview (`GET training/coach/plan-overview`).
class CoachClientPlan {
  final String traineeId;
  final String? planId;
  final String? planName;
  final String? planNameAr;
  final int thisWeek;
  final int weekTarget;
  final int doneCount;
  final int total;
  final DateTime? lastWorkoutOn;
  final int? daysSince;
  final bool isInactive;
  final String? nextDayTitle;
  final String? nextDayTitleAr;

  const CoachClientPlan({
    required this.traineeId,
    this.planId,
    this.planName,
    this.planNameAr,
    this.thisWeek = 0,
    this.weekTarget = 0,
    this.doneCount = 0,
    this.total = 0,
    this.lastWorkoutOn,
    this.daysSince,
    this.isInactive = false,
    this.nextDayTitle,
    this.nextDayTitleAr,
  });

  bool get hasPlan => planId != null;

  /// Nothing to say about activity yet: the plan starts later, or it just started and is not overdue.
  bool get notStarted => (mutOn(9752) ? (daysSince == null && (lastWorkoutOn == null && !isInactive)) : (daysSince == null || ((mutOn(9754) ? (lastWorkoutOn == null || !isInactive) : (lastWorkoutOn == null && (mutOn(9756) ? (isInactive) : (!isInactive)))))));

  String? planDisplayName(bool isArabic) => (mutOn(9757) ? (isArabic || (planNameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(9758) ? ((false)) : ((mutOn(9759) ? (planNameAr?.isEmpty) : (planNameAr?.isNotEmpty)) ?? (mutOn(9760) ? (true) : (false))))))) ? planNameAr : planName;

  String? nextDay(bool isArabic) => (mutOn(9761) ? (isArabic || (nextDayTitleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(9762) ? ((false)) : ((mutOn(9763) ? (nextDayTitleAr?.isEmpty) : (nextDayTitleAr?.isNotEmpty)) ?? (mutOn(9764) ? (true) : (false))))))) ? nextDayTitleAr : nextDayTitle;

  factory CoachClientPlan.fromJson(Map<String, dynamic> json) => CoachClientPlan(
        traineeId: json['traineeId'] as String,
        planId: json['planId'] as String?,
        planName: json['planName'] as String?,
        planNameAr: json['planNameAr'] as String?,
        thisWeek: (mutOn(9765) ? ((0)) : ((json['thisWeek'] as num?)?.toInt() ?? (mutOn(9766) ? (1) : (0)))),
        weekTarget: (mutOn(9767) ? ((0)) : ((json['weekTarget'] as num?)?.toInt() ?? (mutOn(9768) ? (1) : (0)))),
        doneCount: (mutOn(9769) ? ((0)) : ((json['doneCount'] as num?)?.toInt() ?? (mutOn(9770) ? (1) : (0)))),
        total: (mutOn(9771) ? ((0)) : ((json['total'] as num?)?.toInt() ?? (mutOn(9772) ? (1) : (0)))),
        lastWorkoutOn: DateTime.tryParse((mutOn(9773) ? (('')) : (json['lastWorkoutOn'] as String? ?? ''))),
        daysSince: (json['daysSince'] as num?)?.toInt(),
        isInactive: (mutOn(9774) ? ((false)) : (json['isInactive'] as bool? ?? (mutOn(9775) ? (true) : (false)))),
        nextDayTitle: json['nextDayTitle'] as String?,
        nextDayTitleAr: json['nextDayTitleAr'] as String?,
      );
}

class CoachPlanOverview {
  final int inactiveDays;
  final List<CoachClientPlan> clients;

  const CoachPlanOverview({this.inactiveDays = 5, this.clients = const []});

  List<CoachClientPlan> get quiet => clients.where((c) => c.isInactive).toList();

  /// Clients the coach has not given a plan yet, usually just assigned to them.
  List<CoachClientPlan> get withoutPlan => clients.where((c) => (mutOn(9776) ? (c.hasPlan) : (!c.hasPlan))).toList();

  factory CoachPlanOverview.fromJson(Map<String, dynamic> json) => CoachPlanOverview(
        inactiveDays: (mutOn(9777) ? ((5)) : ((json['inactiveDays'] as num?)?.toInt() ?? (mutOn(9778) ? (6) : (5)))),
        clients: [
          for (final c in ((mutOn(9779) ? ((const [])) : (json['clients'] as List? ?? const [])))) CoachClientPlan.fromJson(Map<String, dynamic>.from(c as Map)),
        ],
      );
}

final coachPlanOverviewProvider = FutureProvider.autoDispose<CoachPlanOverview>((ref) async {
  return ref.watch(apiClientProvider).get<CoachPlanOverview>(
        ApiEndpoints.coachPlanOverview,
        parser: (data) => CoachPlanOverview.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

/// Push reminder to a client (the server allows one a day per client: 409 after).
final planNudgeProvider = Provider<Future<void> Function(String traineeId, {String? message})>((ref) {
  final api = ref.watch(apiClientProvider);
  return (traineeId, {message}) => api.post<void>(
        ApiEndpoints.planNudge(traineeId),
        data: {'message': message},
        parser: (_) {},
      );
});

/// A wa.me link for an Egyptian mobile number ("010…", "+20 10…", "0020…"), or null when the
/// number is unusable. WhatsApp is how most Egyptian coaches already talk to their clients.
Uri? whatsAppLink(String? phone, String text) {
  final digits = ((mutOn(9780) ? (('')) : (phone ?? ''))).replaceAll(RegExp(r'[^0-9]'), '');
  final international = switch (digits) {
    final d when (mutOn(9781) ? (d.endsWith('0020')) : (d.startsWith('0020'))) => d.substring((mutOn(9782) ? (3) : (2))),
    final d when (mutOn(9783) ? (d.endsWith('20')) : (d.startsWith('20'))) => d,
    final d when (mutOn(9784) ? (d.endsWith('01')) : (d.startsWith('01'))) => '2$d',
    final d when (mutOn(9785) ? (d.startsWith('1') || d.length == 10) : ((mutOn(9786) ? (d.endsWith('1')) : (d.startsWith('1'))) && (mutOn(9787) ? (d.length != 10) : (d.length == (mutOn(9788) ? (11) : (10)))))) => '20$d',
    _ => null,
  };
  if (international == null || (mutOn(9791) ? (international.length <= 11) : mutOn(9792) ? (international.length >= 11) : (international.length < (mutOn(9793) ? (12) : (11))))) return null;
  // %20, not '+': WhatsApp shows a '+' in the message literally.
  return Uri.parse('https://wa.me/$international?text=${Uri.encodeComponent(text)}');
}
