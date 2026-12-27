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
  bool get notStarted => (mutOn(9644) ? (daysSince == null && (lastWorkoutOn == null && !isInactive)) : (daysSince == null || ((mutOn(9646) ? (lastWorkoutOn == null || !isInactive) : (lastWorkoutOn == null && (mutOn(9648) ? (isInactive) : (!isInactive)))))));

  String? planDisplayName(bool isArabic) => (mutOn(9649) ? (isArabic || (planNameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(9650) ? ((false)) : ((mutOn(9651) ? (planNameAr?.isEmpty) : (planNameAr?.isNotEmpty)) ?? (mutOn(9652) ? (true) : (false))))))) ? planNameAr : planName;

  String? nextDay(bool isArabic) => (mutOn(9653) ? (isArabic || (nextDayTitleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(9654) ? ((false)) : ((mutOn(9655) ? (nextDayTitleAr?.isEmpty) : (nextDayTitleAr?.isNotEmpty)) ?? (mutOn(9656) ? (true) : (false))))))) ? nextDayTitleAr : nextDayTitle;

  factory CoachClientPlan.fromJson(Map<String, dynamic> json) => CoachClientPlan(
        traineeId: json['traineeId'] as String,
        planId: json['planId'] as String?,
        planName: json['planName'] as String?,
        planNameAr: json['planNameAr'] as String?,
        thisWeek: (mutOn(9657) ? ((0)) : ((json['thisWeek'] as num?)?.toInt() ?? (mutOn(9658) ? (1) : (0)))),
        weekTarget: (mutOn(9659) ? ((0)) : ((json['weekTarget'] as num?)?.toInt() ?? (mutOn(9660) ? (1) : (0)))),
        doneCount: (mutOn(9661) ? ((0)) : ((json['doneCount'] as num?)?.toInt() ?? (mutOn(9662) ? (1) : (0)))),
        total: (mutOn(9663) ? ((0)) : ((json['total'] as num?)?.toInt() ?? (mutOn(9664) ? (1) : (0)))),
        lastWorkoutOn: DateTime.tryParse((mutOn(9665) ? (('')) : (json['lastWorkoutOn'] as String? ?? ''))),
        daysSince: (json['daysSince'] as num?)?.toInt(),
        isInactive: (mutOn(9666) ? ((false)) : (json['isInactive'] as bool? ?? (mutOn(9667) ? (true) : (false)))),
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
  List<CoachClientPlan> get withoutPlan => clients.where((c) => (mutOn(9668) ? (c.hasPlan) : (!c.hasPlan))).toList();

  factory CoachPlanOverview.fromJson(Map<String, dynamic> json) => CoachPlanOverview(
        inactiveDays: (mutOn(9669) ? ((5)) : ((json['inactiveDays'] as num?)?.toInt() ?? (mutOn(9670) ? (6) : (5)))),
        clients: [
          for (final c in ((mutOn(9671) ? ((const [])) : (json['clients'] as List? ?? const [])))) CoachClientPlan.fromJson(Map<String, dynamic>.from(c as Map)),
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
  final digits = ((mutOn(9672) ? (('')) : (phone ?? ''))).replaceAll(RegExp(r'[^0-9]'), '');
  final international = switch (digits) {
    final d when (mutOn(9673) ? (d.endsWith('0020')) : (d.startsWith('0020'))) => d.substring((mutOn(9674) ? (3) : (2))),
    final d when (mutOn(9675) ? (d.endsWith('20')) : (d.startsWith('20'))) => d,
    final d when (mutOn(9676) ? (d.endsWith('01')) : (d.startsWith('01'))) => '2$d',
    final d when (mutOn(9677) ? (d.startsWith('1') || d.length == 10) : ((mutOn(9678) ? (d.endsWith('1')) : (d.startsWith('1'))) && (mutOn(9679) ? (d.length != 10) : (d.length == (mutOn(9680) ? (11) : (10)))))) => '20$d',
    _ => null,
  };
  if (international == null || (mutOn(9683) ? (international.length <= 11) : mutOn(9684) ? (international.length >= 11) : (international.length < (mutOn(9685) ? (12) : (11))))) return null;
  // %20, not '+': WhatsApp shows a '+' in the message literally.
  return Uri.parse('https://wa.me/$international?text=${Uri.encodeComponent(text)}');
}
