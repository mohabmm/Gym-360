import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// A trainee who finished a free trial and has not bought a package (pt.trial_end_alerts).
class NotConvertedTrial {
  final String packageId;
  final String memberId;
  final String memberName;
  final String? memberPhone;
  final String trainerName;
  final DateTime finishedAt;
  final int daysSinceFinished;
  final bool windowClosed;

  const NotConvertedTrial({
    required this.packageId,
    required this.memberId,
    required this.memberName,
    this.memberPhone,
    required this.trainerName,
    required this.finishedAt,
    required this.daysSinceFinished,
    required this.windowClosed,
  });

  factory NotConvertedTrial.fromJson(Map<String, dynamic> j) =>
      NotConvertedTrial(
        packageId: j['packageId'] as String? ?? '',
        memberId: j['memberId'] as String? ?? '',
        memberName: j['memberName'] as String? ?? '',
        memberPhone: j['memberPhone'] as String?,
        trainerName: j['trainerName'] as String? ?? '',
        finishedAt: DateTime.tryParse(j['finishedAt'] as String? ?? '') ??
            DateTime.now(),
        daysSinceFinished: (j['daysSinceFinished'] as num?)?.toInt() ?? 0,
        windowClosed: j['conversionWindowClosed'] == true,
      );
}

/// A member whose paid package is used up and who has not bought the next one.
class FinishedPackage {
  final String packageId;
  final String memberId;
  final String memberName;
  final String? memberPhone;
  final String trainerId;
  final String trainerName;
  final int totalSessions;
  final DateTime finishedAt;
  final int daysSinceFinished;

  FinishedPackage.fromJson(Map<String, dynamic> j)
      : packageId = j['packageId'] as String? ?? '',
        memberId = j['memberId'] as String? ?? '',
        memberName = j['memberName'] as String? ?? '',
        memberPhone = j['memberPhone'] as String?,
        trainerId = j['trainerId'] as String? ?? '',
        trainerName = j['trainerName'] as String? ?? '',
        totalSessions = (j['totalSessions'] as num?)?.toInt() ?? 0,
        finishedAt = (DateTime.tryParse(j['finishedAt'] as String? ?? '') ?? DateTime.now()).toLocal(),
        daysSinceFinished = (j['daysSinceFinished'] as num?)?.toInt() ?? 0;
}

/// Who finished a paid package and did not renew, the latest first.
final finishedPackagesProvider = FutureProvider.autoDispose<List<FinishedPackage>>((ref) =>
    ref.watch(apiClientProvider).get<List<FinishedPackage>>(
          ApiEndpoints.finishedPackages,
          parser: (data) =>
              [for (final row in data as List) FinishedPackage.fromJson(Map<String, dynamic>.from(row as Map))],
        ));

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
        trainerId: j['trainerId'] as String? ?? '',
        trainerName: j['trainerName'] as String? ?? '',
        trialsFinished: (j['trialsFinished'] as num?)?.toInt() ?? 0,
        trialsConverted: (j['trialsConverted'] as num?)?.toInt() ?? 0,
        conversionRate: (j['conversionRate'] as num?)?.toDouble() ?? 0,
        renewals: (j['renewals'] as num?)?.toInt() ?? 0,
        newPaidPackages: (j['newPaidPackages'] as num?)?.toInt() ?? 0,
        sessionsLogged: (j['sessionsLogged'] as num?)?.toInt() ?? 0,
      );

  /// Paid packages sold in the period under this coach's name: first-time ones plus renewals.
  /// Free trials are not sales.
  int get packagesSold => newPaidPackages + renewals;
}

/// Money for packages in the period: taken from members, and given back to them.
class PeriodMoney {
  final double received;
  final double givenBack;

  const PeriodMoney({required this.received, required this.givenBack});

  /// What the till has more than before.
  double get kept => received - givenBack;

  /// Null from a server that does not count it: nothing is shown then, a zero would be a lie.
  static PeriodMoney? of(Map<String, dynamic> totals) {
    final received = totals['moneyReceived'];
    if (received is! num) return null;
    return PeriodMoney(received: received.toDouble(), givenBack: (totals['moneyGivenBack'] as num?)?.toDouble() ?? 0);
  }
}

class PtDashboard {
  final PtCoachRow totals;
  final PeriodMoney? money;
  final int activeTrials;
  final int notConverted;
  final List<PtCoachRow> coaches;

  const PtDashboard(
      {required this.totals,
      this.money,
      required this.activeTrials,
      required this.notConverted,
      required this.coaches});

  factory PtDashboard.fromJson(Map<String, dynamic> j) {
    final t = Map<String, dynamic>.from(j['totals'] as Map? ?? const {});
    return PtDashboard(
      totals: PtCoachRow.fromJson({...t, 'trainerId': '', 'trainerName': ''}),
      money: PeriodMoney.of(t),
      activeTrials: (t['activeTrials'] as num?)?.toInt() ?? 0,
      notConverted: (t['notConvertedTrials'] as num?)?.toInt() ?? 0,
      coaches: (j['coaches'] as List? ?? const [])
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

/// Today only, for closing the till in the evening.
const ptToday = 1;

/// The period value that means "since the first day of this month" instead of a number of days.
const ptThisMonth = 0;

/// When the period [days] starts for a dashboard read at [now] (the device's own time, so
/// "this month" is the month the owner sees on the wall): [ptThisMonth] starts on the 1st at
/// midnight, any other value is that many calendar days with today as the last: 7 days counted 8, the
/// half of today and the half of the same day a week ago included.
DateTime ptPeriodStart(int days, DateTime now) =>
    days == ptThisMonth ? DateTime(now.year, now.month) : DateTime(now.year, now.month, now.day - (days - 1));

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
