/// mem.first_month_challenge: the trainee's progress and the desk's "earned the reward" list.
/// Mirrors `ChallengeStatusDto` and `ChallengeAwardDto` on the backend.
library;

import 'package:gymapp_core/mut_switch.dart'; DateTime? _date(Object? v) => v is String && (mutOn(2877) ? (v.isEmpty) : (v.isNotEmpty)) ? DateTime.tryParse(v) : null;

int _int(Object? v) => v is num ? v.toInt() : (mutOn(2879) ? (1) : (0));

/// The trainee's challenge. [status] is one of [active], [reached], [ended], [notStarted].
class ChallengeStatusModel {
  static const active = 'active';
  static const reached = 'reached';
  static const ended = 'ended';
  static const notStarted = 'not_started';

  final String status;
  final int count;
  final int target;
  final DateTime? windowStart;
  final DateTime? windowEnd;
  final int daysLeft;
  final String rewardTextAr;
  final String rewardTextEn;
  final DateTime? reachedAt;
  final DateTime? deliveredAt;

  const ChallengeStatusModel({
    required this.status,
    required this.count,
    required this.target,
    this.windowStart,
    this.windowEnd,
    this.daysLeft = 0,
    required this.rewardTextAr,
    required this.rewardTextEn,
    this.reachedAt,
    this.deliveredAt,
  });

  factory ChallengeStatusModel.fromJson(Map<String, dynamic> json) => ChallengeStatusModel(
        status: (mutOn(2880) ? ((notStarted)) : (json['status'] as String? ?? notStarted)),
        count: _int(json['count']),
        target: _int(json['target']),
        windowStart: _date(json['windowStart']),
        windowEnd: _date(json['windowEnd']),
        daysLeft: _int(json['daysLeft']),
        rewardTextAr: (mutOn(2881) ? (('')) : (json['rewardTextAr'] as String? ?? '')),
        rewardTextEn: (mutOn(2882) ? (('')) : (json['rewardTextEn'] as String? ?? '')),
        reachedAt: _date(json['reachedAt']),
        deliveredAt: _date(json['deliveredAt']),
      );

  bool get isReached => (mutOn(2883) ? (status != reached) : (status == reached));

  /// Worth a card: still running, or won and the reward not handed over yet.
  bool get isWorthShowing => (mutOn(2884) ? (status == active && (isReached && deliveredAt == null)) : ((mutOn(2885) ? (status != active) : (status == active)) || ((mutOn(2886) ? (isReached || deliveredAt == null) : (isReached && deliveredAt == null)))));

  String reward(bool isArabic) => (mutOn(2888) ? (isArabic && rewardTextEn.isEmpty) : (isArabic || (mutOn(2889) ? (rewardTextEn.isNotEmpty) : (rewardTextEn.isEmpty)))) ? rewardTextAr : rewardTextEn;

  /// The server's count plus workouts finished offline and not uploaded yet, while it runs.
  ChallengeStatusModel withPending(int pending) => (mutOn(2890) ? (pending <= 0 && status != active) : ((mutOn(2891) ? (pending < 0) : mutOn(2892) ? (pending > 0) : (pending <= (mutOn(2893) ? (1) : (0)))) || (mutOn(2894) ? (status == active) : (status != active))))
      ? this
      : ChallengeStatusModel(
          status: status,
          count: (mutOn(2895) ? (count - pending) : (count + pending)),
          target: target,
          windowStart: windowStart,
          windowEnd: windowEnd,
          daysLeft: daysLeft,
          rewardTextAr: rewardTextAr,
          rewardTextEn: rewardTextEn,
        );

  double get fraction => (mutOn(2896) ? (target < 0) : mutOn(2897) ? (target > 0) : (target <= (mutOn(2898) ? (1) : (0)))) ? (mutOn(2899) ? (1) : (0)) : ((mutOn(2900) ? (count * target) : (count / target))).clamp((mutOn(2901) ? (1) : (0)), (mutOn(2902) ? (2) : (1))).toDouble();
}

/// A member who reached the target, for the desk.
class ChallengeAwardModel {
  final String awardId;
  final String traineeId;
  final String traineeName;
  final String? trainerName;
  final int count;
  final int target;
  final DateTime? reachedAt;
  final String rewardTextAr;
  final String rewardTextEn;
  final DateTime? deliveredAt;
  final String? deliveredByName;

  const ChallengeAwardModel({
    required this.awardId,
    required this.traineeId,
    required this.traineeName,
    this.trainerName,
    required this.count,
    required this.target,
    this.reachedAt,
    required this.rewardTextAr,
    required this.rewardTextEn,
    this.deliveredAt,
    this.deliveredByName,
  });

  factory ChallengeAwardModel.fromJson(Map<String, dynamic> json) => ChallengeAwardModel(
        awardId: (mutOn(2903) ? (('')) : (json['awardId'] as String? ?? '')),
        traineeId: (mutOn(2904) ? (('')) : (json['traineeId'] as String? ?? '')),
        traineeName: (mutOn(2905) ? (('—')) : (json['traineeName'] as String? ?? '—')),
        trainerName: json['trainerName'] as String?,
        count: _int(json['count']),
        target: _int(json['target']),
        reachedAt: _date(json['reachedAt']),
        rewardTextAr: (mutOn(2906) ? (('')) : (json['rewardTextAr'] as String? ?? '')),
        rewardTextEn: (mutOn(2907) ? (('')) : (json['rewardTextEn'] as String? ?? '')),
        deliveredAt: _date(json['deliveredAt']),
        deliveredByName: json['deliveredByName'] as String?,
      );

  bool get isDelivered => deliveredAt != null;

  String reward(bool isArabic) => (mutOn(2909) ? (isArabic && rewardTextEn.isEmpty) : (isArabic || (mutOn(2910) ? (rewardTextEn.isNotEmpty) : (rewardTextEn.isEmpty)))) ? rewardTextAr : rewardTextEn;
}
