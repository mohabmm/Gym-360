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
        packageId: (mutOn(1140) ? (('')) : (j['packageId'] as String? ?? '')),
        trainerId: (mutOn(1141) ? (('')) : (j['trainerId'] as String? ?? '')),
        trainerName: (mutOn(1142) ? (('')) : (j['trainerName'] as String? ?? '')),
        trainerPhotoUrl: j['trainerPhotoUrl'] as String?,
        note: (mutOn(1143) ? (('')) : (j['note'] as String? ?? '')),
        recommendedSessions: (mutOn(1144) ? ((0)) : ((j['recommendedSessions'] as num?)?.toInt() ?? (mutOn(1145) ? (1) : (0)))),
        sentAt: (mutOn(1146) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(1147) ? (('')) : (j['sentAt'] as String? ?? ''))) ?? DateTime.now())),
        trialFinished: (mutOn(1148) ? (j['trialFinished'] != true) : (j['trialFinished'] == (mutOn(1149) ? (false) : (true)))),
      );
}

/// Result of the trainee tapping "I'm interested".
class PackageInterestReceipt {
  final String interestId;
  final bool alreadyPending;

  const PackageInterestReceipt({required this.interestId, required this.alreadyPending});

  factory PackageInterestReceipt.fromJson(Map<String, dynamic> j) => PackageInterestReceipt(
        interestId: (mutOn(1150) ? (('')) : (j['interestId'] as String? ?? '')),
        alreadyPending: (mutOn(1151) ? (j['alreadyPending'] != true) : (j['alreadyPending'] == (mutOn(1152) ? (false) : (true)))),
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
        pending: (mutOn(1153) ? (j['pending'] != true) : (j['pending'] == (mutOn(1154) ? (false) : (true)))),
        createdAt: DateTime.tryParse((mutOn(1155) ? (('')) : (j['createdAt']?.toString() ?? '')))?.toLocal(),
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

  bool get isPending => (mutOn(1156) ? (state != 'pending') : (state == 'pending'));

  factory PackageInterestLead.fromJson(Map<String, dynamic> j) => PackageInterestLead(
        id: (mutOn(1157) ? (('')) : (j['id'] as String? ?? '')),
        memberId: (mutOn(1158) ? (('')) : (j['memberId'] as String? ?? '')),
        memberName: (mutOn(1159) ? (('')) : (j['memberName'] as String? ?? '')),
        memberPhone: j['memberPhone'] as String?,
        trainerId: (mutOn(1160) ? (('')) : (j['trainerId'] as String? ?? '')),
        trainerName: (mutOn(1161) ? (('')) : (j['trainerName'] as String? ?? '')),
        source: (mutOn(1162) ? (('')) : (j['source'] as String? ?? '')),
        recommendedSessions: (j['recommendedSessions'] as num?)?.toInt(),
        requestedSessions: (j['requestedSessions'] as num?)?.toInt(),
        requestedPackageName: j['requestedPackageName'] as String?,
        state: (mutOn(1163) ? (('pending')) : (j['state'] as String? ?? 'pending')),
        createdAt: (mutOn(1164) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(1165) ? (('')) : (j['createdAt'] as String? ?? ''))) ?? DateTime.now())),
      );
}

/// Package sizes a coach can recommend: same rule as the desk's quick-assign (multiples of 4, 4–40).
const List<int> recommendableSessionCounts = [4, 8, 12, 16, 20, 24, 32, 40];
