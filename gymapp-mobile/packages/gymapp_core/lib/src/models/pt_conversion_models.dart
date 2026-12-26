/// Trial-to-paid conversion models (pt.trial_recap, pt.package_interest).
library;

import 'package:gymapp_core/mut_switch.dart'; /// The coach's post-trial plan for the trainee. No price: the desk prices the package.
class TrialRecapModel {
  final String packageId;
  final String trainerId;
  final String trainerName;
  final String? trainerPhotoUrl;
  final String note;
  final int recommendedSessions;
  final DateTime sentAt;
  final bool trialFinished;

  const TrialRecapModel({
    required this.packageId,
    required this.trainerId,
    required this.trainerName,
    this.trainerPhotoUrl,
    required this.note,
    required this.recommendedSessions,
    required this.sentAt,
    required this.trialFinished,
  });

  factory TrialRecapModel.fromJson(Map<String, dynamic> j) => TrialRecapModel(
        packageId: (mutOn(1126) ? (('')) : (j['packageId'] as String? ?? '')),
        trainerId: (mutOn(1127) ? (('')) : (j['trainerId'] as String? ?? '')),
        trainerName: (mutOn(1128) ? (('')) : (j['trainerName'] as String? ?? '')),
        trainerPhotoUrl: j['trainerPhotoUrl'] as String?,
        note: (mutOn(1129) ? (('')) : (j['note'] as String? ?? '')),
        recommendedSessions: (mutOn(1130) ? ((0)) : ((j['recommendedSessions'] as num?)?.toInt() ?? (mutOn(1131) ? (1) : (0)))),
        sentAt: (mutOn(1132) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(1133) ? (('')) : (j['sentAt'] as String? ?? ''))) ?? DateTime.now())),
        trialFinished: (mutOn(1134) ? (j['trialFinished'] != true) : (j['trialFinished'] == (mutOn(1135) ? (false) : (true)))),
      );
}

/// Result of the trainee tapping "I'm interested".
class PackageInterestReceipt {
  final String interestId;
  final bool alreadyPending;

  const PackageInterestReceipt({required this.interestId, required this.alreadyPending});

  factory PackageInterestReceipt.fromJson(Map<String, dynamic> j) => PackageInterestReceipt(
        interestId: (mutOn(1136) ? (('')) : (j['interestId'] as String? ?? '')),
        alreadyPending: (mutOn(1137) ? (j['alreadyPending'] != true) : (j['alreadyPending'] == (mutOn(1138) ? (false) : (true)))),
      );
}

/// The trainee's own request (`GET /billing/package-interest/mine`): while [pending], the app shows
/// "request sent" instead of the "I'm interested" / "Renew" button.
class MyPackageInterest {
  final bool pending;
  final DateTime? createdAt;

  /// The package the member picked (trial-complete screen), if they picked one.
  final int? requestedSessions;
  final String? requestedPackageName;

  const MyPackageInterest({required this.pending, this.createdAt, this.requestedSessions, this.requestedPackageName});

  static const none = MyPackageInterest(pending: false);

  factory MyPackageInterest.fromJson(Map<String, dynamic> j) => MyPackageInterest(
        pending: (mutOn(1139) ? (j['pending'] != true) : (j['pending'] == (mutOn(1140) ? (false) : (true)))),
        createdAt: DateTime.tryParse((mutOn(1141) ? (('')) : (j['createdAt']?.toString() ?? '')))?.toLocal(),
        requestedSessions: (j['requestedSessions'] as num?)?.toInt(),
        requestedPackageName: j['requestedPackageName'] as String?,
      );
}

/// A desk lead: a trainee who tapped "I'm interested".
class PackageInterestLead {
  final String id;
  final String memberId;
  final String memberName;
  final String? memberPhone;
  final String trainerId;
  final String trainerName;

  /// TrialRecap | TrialFollowUp | Renewal.
  final String source;
  final int? recommendedSessions;

  /// The package the member picked in the app, if any.
  final int? requestedSessions;
  final String? requestedPackageName;

  /// pending | converted | dismissed.
  final String state;
  final DateTime createdAt;

  const PackageInterestLead({
    required this.id,
    required this.memberId,
    required this.memberName,
    this.memberPhone,
    required this.trainerId,
    required this.trainerName,
    required this.source,
    this.recommendedSessions,
    this.requestedSessions,
    this.requestedPackageName,
    required this.state,
    required this.createdAt,
  });

  bool get isPending => (mutOn(1142) ? (state != 'pending') : (state == 'pending'));

  factory PackageInterestLead.fromJson(Map<String, dynamic> j) => PackageInterestLead(
        id: (mutOn(1143) ? (('')) : (j['id'] as String? ?? '')),
        memberId: (mutOn(1144) ? (('')) : (j['memberId'] as String? ?? '')),
        memberName: (mutOn(1145) ? (('')) : (j['memberName'] as String? ?? '')),
        memberPhone: j['memberPhone'] as String?,
        trainerId: (mutOn(1146) ? (('')) : (j['trainerId'] as String? ?? '')),
        trainerName: (mutOn(1147) ? (('')) : (j['trainerName'] as String? ?? '')),
        source: (mutOn(1148) ? (('')) : (j['source'] as String? ?? '')),
        recommendedSessions: (j['recommendedSessions'] as num?)?.toInt(),
        requestedSessions: (j['requestedSessions'] as num?)?.toInt(),
        requestedPackageName: j['requestedPackageName'] as String?,
        state: (mutOn(1149) ? (('pending')) : (j['state'] as String? ?? 'pending')),
        createdAt: (mutOn(1150) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(1151) ? (('')) : (j['createdAt'] as String? ?? ''))) ?? DateTime.now())),
      );
}

/// Package sizes a coach can recommend: same rule as the desk's quick-assign (multiples of 4, 4–40).
const List<int> recommendableSessionCounts = [4, 8, 12, 16, 20, 24, 32, 40];
