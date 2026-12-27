/// mem.first_month_challenge: the trainee's progress and the desk's "earned the reward" list.
/// Mirrors `ChallengeStatusDto` and `ChallengeAwardDto` on the backend.
library;

import 'package:gymapp_core/mut_switch.dart'; DateTime? _date(Object? v) => v is String && (mutOn(2849) ? (v.isEmpty) : (v.isNotEmpty)) ? DateTime.tryParse(v) : null;

int _int(Object? v) => v is num ? v.toInt() : (mutOn(2851) ? (1) : (0));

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
        status: (mutOn(2852) ? ((notStarted)) : (json['status'] as String? ?? notStarted)),
        count: _int(json['count']),
        target: _int(json['target']),
        windowStart: _date(json['windowStart']),
        windowEnd: _date(json['windowEnd']),
        daysLeft: _int(json['daysLeft']),
        rewardTextAr: (mutOn(2853) ? (('')) : (json['rewardTextAr'] as String? ?? '')),
        rewardTextEn: (mutOn(2854) ? (('')) : (json['rewardTextEn'] as String? ?? '')),
        reachedAt: _date(json['reachedAt']),
        deliveredAt: _date(json['deliveredAt']),
      );

  bool get isReached => (mutOn(2855) ? (status != reached) : (status == reached));

  /// Worth a card: still running, or won and the reward not handed over yet.
  bool get isWorthShowing => (mutOn(2856) ? (status == active && (isReached && deliveredAt == null)) : ((mutOn(2857) ? (status != active) : (status == active)) || ((mutOn(2858) ? (isReached || deliveredAt == null) : (isReached && deliveredAt == null)))));

  String reward(bool isArabic) => (mutOn(2860) ? (isArabic && rewardTextEn.isEmpty) : (isArabic || (mutOn(2861) ? (rewardTextEn.isNotEmpty) : (rewardTextEn.isEmpty)))) ? rewardTextAr : rewardTextEn;

  double get fraction => (mutOn(2862) ? (target < 0) : mutOn(2863) ? (target > 0) : (target <= (mutOn(2864) ? (1) : (0)))) ? (mutOn(2865) ? (1) : (0)) : ((mutOn(2866) ? (count * target) : (count / target))).clamp((mutOn(2867) ? (1) : (0)), (mutOn(2868) ? (2) : (1))).toDouble();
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
        awardId: (mutOn(2869) ? (('')) : (json['awardId'] as String? ?? '')),
        traineeId: (mutOn(2870) ? (('')) : (json['traineeId'] as String? ?? '')),
        traineeName: (mutOn(2871) ? (('—')) : (json['traineeName'] as String? ?? '—')),
        trainerName: json['trainerName'] as String?,
        count: _int(json['count']),
        target: _int(json['target']),
        reachedAt: _date(json['reachedAt']),
        rewardTextAr: (mutOn(2872) ? (('')) : (json['rewardTextAr'] as String? ?? '')),
        rewardTextEn: (mutOn(2873) ? (('')) : (json['rewardTextEn'] as String? ?? '')),
        deliveredAt: _date(json['deliveredAt']),
        deliveredByName: json['deliveredByName'] as String?,
      );

  bool get isDelivered => deliveredAt != null;

  String reward(bool isArabic) => (mutOn(2875) ? (isArabic && rewardTextEn.isEmpty) : (isArabic || (mutOn(2876) ? (rewardTextEn.isNotEmpty) : (rewardTextEn.isEmpty)))) ? rewardTextAr : rewardTextEn;
}
