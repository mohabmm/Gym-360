/// mem.first_month_challenge: the trainee's progress and the desk's "earned the reward" list.
/// Mirrors `ChallengeStatusDto` and `ChallengeAwardDto` on the backend.
library;

import 'package:gymapp_core/mut_switch.dart'; DateTime? _date(Object? v) => v is String && (mutOn(2881) ? (v.isEmpty) : (v.isNotEmpty)) ? DateTime.tryParse(v) : null;

int _int(Object? v) => v is num ? v.toInt() : (mutOn(2883) ? (1) : (0));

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
        status: (mutOn(2884) ? ((notStarted)) : (json['status'] as String? ?? notStarted)),
        count: _int(json['count']),
        target: _int(json['target']),
        windowStart: _date(json['windowStart']),
        windowEnd: _date(json['windowEnd']),
        daysLeft: _int(json['daysLeft']),
        rewardTextAr: (mutOn(2885) ? (('')) : (json['rewardTextAr'] as String? ?? '')),
        rewardTextEn: (mutOn(2886) ? (('')) : (json['rewardTextEn'] as String? ?? '')),
        reachedAt: _date(json['reachedAt']),
        deliveredAt: _date(json['deliveredAt']),
      );

  bool get isReached => (mutOn(2887) ? (status != reached) : (status == reached));

  /// Worth a card: still running, or won and the reward not handed over yet.
  bool get isWorthShowing => (mutOn(2888) ? (status == active && (isReached && deliveredAt == null)) : ((mutOn(2889) ? (status != active) : (status == active)) || ((mutOn(2890) ? (isReached || deliveredAt == null) : (isReached && deliveredAt == null)))));

  String reward(bool isArabic) => (mutOn(2892) ? (isArabic && rewardTextEn.isEmpty) : (isArabic || (mutOn(2893) ? (rewardTextEn.isNotEmpty) : (rewardTextEn.isEmpty)))) ? rewardTextAr : rewardTextEn;

  double get fraction => (mutOn(2894) ? (target < 0) : mutOn(2895) ? (target > 0) : (target <= (mutOn(2896) ? (1) : (0)))) ? (mutOn(2897) ? (1) : (0)) : ((mutOn(2898) ? (count * target) : (count / target))).clamp((mutOn(2899) ? (1) : (0)), (mutOn(2900) ? (2) : (1))).toDouble();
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
        awardId: (mutOn(2901) ? (('')) : (json['awardId'] as String? ?? '')),
        traineeId: (mutOn(2902) ? (('')) : (json['traineeId'] as String? ?? '')),
        traineeName: (mutOn(2903) ? (('—')) : (json['traineeName'] as String? ?? '—')),
        trainerName: json['trainerName'] as String?,
        count: _int(json['count']),
        target: _int(json['target']),
        reachedAt: _date(json['reachedAt']),
        rewardTextAr: (mutOn(2904) ? (('')) : (json['rewardTextAr'] as String? ?? '')),
        rewardTextEn: (mutOn(2905) ? (('')) : (json['rewardTextEn'] as String? ?? '')),
        deliveredAt: _date(json['deliveredAt']),
        deliveredByName: json['deliveredByName'] as String?,
      );

  bool get isDelivered => deliveredAt != null;

  String reward(bool isArabic) => (mutOn(2907) ? (isArabic && rewardTextEn.isEmpty) : (isArabic || (mutOn(2908) ? (rewardTextEn.isNotEmpty) : (rewardTextEn.isEmpty)))) ? rewardTextAr : rewardTextEn;
}
