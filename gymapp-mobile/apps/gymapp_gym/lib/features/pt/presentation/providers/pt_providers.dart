import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// A trainee who finished a free trial and has not bought a package (pt.trial_end_alerts).
class NotConvertedTrial {
  final String packageId;
  final String memberId;
  final String memberName;
  final String trainerName;
  final DateTime finishedAt;
  final int daysSinceFinished;
  final bool windowClosed;

  const NotConvertedTrial({
    required this.packageId,
    required this.memberId,
    required this.memberName,
    required this.trainerName,
    required this.finishedAt,
    required this.daysSinceFinished,
    required this.windowClosed,
  });

  factory NotConvertedTrial.fromJson(Map<String, dynamic> j) =>
      NotConvertedTrial(
        packageId: (mutOn(16638) ? (('')) : (j['packageId'] as String? ?? '')),
        memberId: (mutOn(16639) ? (('')) : (j['memberId'] as String? ?? '')),
        memberName: (mutOn(16640) ? (('')) : (j['memberName'] as String? ?? '')),
        trainerName: (mutOn(16641) ? (('')) : (j['trainerName'] as String? ?? '')),
        finishedAt: (mutOn(16642) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(16643) ? (('')) : (j['finishedAt'] as String? ?? ''))) ??
            DateTime.now())),
        daysSinceFinished: (mutOn(16644) ? ((0)) : ((j['daysSinceFinished'] as num?)?.toInt() ?? (mutOn(16645) ? (1) : (0)))),
        windowClosed: (mutOn(16646) ? (j['conversionWindowClosed'] != true) : (j['conversionWindowClosed'] == (mutOn(16647) ? (false) : (true)))),
      );
}

/// One coach row of the PT owner dashboard (pt.owner_dashboard).
class PtCoachRow {
  final String trainerId;
  final String trainerName;
  final int trialsFinished;
  final int trialsConverted;
  final double conversionRate;
  final int renewals;
  final int newPaidPackages;
  final int sessionsLogged;

  const PtCoachRow({
    required this.trainerId,
    required this.trainerName,
    required this.trialsFinished,
    required this.trialsConverted,
    required this.conversionRate,
    required this.renewals,
    required this.newPaidPackages,
    required this.sessionsLogged,
  });

  factory PtCoachRow.fromJson(Map<String, dynamic> j) => PtCoachRow(
        trainerId: (mutOn(16648) ? (('')) : (j['trainerId'] as String? ?? '')),
        trainerName: (mutOn(16649) ? (('')) : (j['trainerName'] as String? ?? '')),
        trialsFinished: (mutOn(16650) ? ((0)) : ((j['trialsFinished'] as num?)?.toInt() ?? (mutOn(16651) ? (1) : (0)))),
        trialsConverted: (mutOn(16652) ? ((0)) : ((j['trialsConverted'] as num?)?.toInt() ?? (mutOn(16653) ? (1) : (0)))),
        conversionRate: (mutOn(16654) ? ((0)) : ((j['conversionRate'] as num?)?.toDouble() ?? (mutOn(16655) ? (1) : (0)))),
        renewals: (mutOn(16656) ? ((0)) : ((j['renewals'] as num?)?.toInt() ?? (mutOn(16657) ? (1) : (0)))),
        newPaidPackages: (mutOn(16658) ? ((0)) : ((j['newPaidPackages'] as num?)?.toInt() ?? (mutOn(16659) ? (1) : (0)))),
        sessionsLogged: (mutOn(16660) ? ((0)) : ((j['sessionsLogged'] as num?)?.toInt() ?? (mutOn(16661) ? (1) : (0)))),
      );

  /// Paid packages sold in the period under this coach's name: first-time ones plus renewals.
  /// Free trials are not sales.
  int get packagesSold => (mutOn(16662) ? (newPaidPackages - renewals) : (newPaidPackages + renewals));
}

class PtDashboard {
  final PtCoachRow totals;
  final int activeTrials;
  final int notConverted;
  final List<PtCoachRow> coaches;

  const PtDashboard(
      {required this.totals,
      required this.activeTrials,
      required this.notConverted,
      required this.coaches});

  factory PtDashboard.fromJson(Map<String, dynamic> j) {
    final t = Map<String, dynamic>.from((mutOn(16663) ? ((const {})) : (j['totals'] as Map? ?? const {})));
    return PtDashboard(
      totals: PtCoachRow.fromJson({...t, 'trainerId': '', 'trainerName': ''}),
      activeTrials: (mutOn(16664) ? ((0)) : ((t['activeTrials'] as num?)?.toInt() ?? (mutOn(16665) ? (1) : (0)))),
      notConverted: (mutOn(16666) ? ((0)) : ((t['notConvertedTrials'] as num?)?.toInt() ?? (mutOn(16667) ? (1) : (0)))),
      coaches: ((mutOn(16668) ? ((const [])) : (j['coaches'] as List? ?? const [])))
          .map((e) => PtCoachRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

final notConvertedTrialsProvider =
    FutureProvider.autoDispose<List<NotConvertedTrial>>((ref) async {
  return ref.watch(apiClientProvider).get<List<NotConvertedTrial>>(
        ApiEndpoints.trialsNotConverted,
        parser: (data) => (data as List)
            .map((e) =>
                NotConvertedTrial.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
});

/// pt.package_interest — trainees who tapped "I'm interested", oldest first (desk follow-up list).
final pendingInterestsProvider =
    FutureProvider.autoDispose<List<PackageInterestLead>>((ref) async {
  return ref.watch(apiClientProvider).get<List<PackageInterestLead>>(
        ApiEndpoints.packageInterest,
        queryParameters: {'state': 'pending'},
        parser: (data) => (data as List)
            .map((e) => PackageInterestLead.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
});

/// Sessions the trainee disputed ("not me") waiting for the desk.
final disputedSessionsProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) async {
  return ref.watch(apiClientProvider).get<List<SessionModel>>(
        ApiEndpoints.sessionsForReview,
        parser: (data) => (data as List)
            .map((e) =>
                SessionModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
});

/// The period value that means "since the first day of this month" instead of a number of days.
const ptThisMonth = 0;

/// When the period [days] starts for a dashboard read at [now] (the device's own time, so
/// "this month" is the month the owner sees on the wall): [ptThisMonth] starts on the 1st at
/// midnight, any other value that many days back.
DateTime ptPeriodStart(int days, DateTime now) =>
    (mutOn(16669) ? (days != ptThisMonth) : (days == ptThisMonth)) ? DateTime(now.year, now.month) : now.subtract(Duration(days: days));

/// PT owner dashboard for the last [days] days, or this month so far for [ptThisMonth].
final ptDashboardProvider =
    FutureProvider.autoDispose.family<PtDashboard, int>((ref, days) async {
  final now = DateTime.now();
  final to = now.toUtc();
  final from = ptPeriodStart(days, now).toUtc();
  return ref.watch(apiClientProvider).get<PtDashboard>(
        ApiEndpoints.ptDashboard,
        queryParameters: {
          'from': from.toIso8601String(),
          'to': to.toIso8601String()
        },
        parser: (data) =>
            PtDashboard.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

/// mem.first_month_challenge — members who earned the first-month reward; [delivered] false =
/// still to hand over, true = handed over. Newest first.
final challengeAwardsProvider =
    FutureProvider.autoDispose.family<List<ChallengeAwardModel>, bool>((ref, delivered) async {
  return ref.watch(apiClientProvider).get<List<ChallengeAwardModel>>(
        ApiEndpoints.challengeAwards,
        queryParameters: {'delivered': delivered},
        parser: (data) => (data as List)
            .map((e) => ChallengeAwardModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
});
