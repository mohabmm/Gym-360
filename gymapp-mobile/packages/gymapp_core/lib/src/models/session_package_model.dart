// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

part 'session_package_model.freezed.dart';
part 'session_package_model.g.dart';

@freezed
class SessionPackageModel with _$SessionPackageModel {
  const factory SessionPackageModel({
    required String id,
    @Default('') String gymId,
    @Default('') String memberId,
    String? memberName,
    @Default('') String trainerId,
    String? trainerName,
    @Default('') String templateId,
    String? packageName,
    @Default(0) int totalSessions,
    @Default(0) int remainingSessions,
    @Default(0) int usedSessions,
    @Default(0) double price,
    @Default('EGP') String currency,
    @Default('Active') String status,
    // pt.trial_sessions: free trial package.
    @Default(false) bool isTrial,
    DateTime? startDate,
    DateTime? expiryDate,
    DateTime? createdAt,
    // PRD /me/packages fields.
    String? name,
    @JsonKey(fromJson: _moneyFromJson, toJson: _moneyToJson)
    MoneyModel? pricePerSession,
    @JsonKey(fromJson: _moneyFromJson, toJson: _moneyToJson)
    MoneyModel? totalPrice,
    DateTime? assignedAt,
    DateTime? expiresAt,
    DateTime? lastUsedAt,
    // When its last session was used; null while it runs, and from an older server.
    DateTime? finishedAt,
    // What was paid of the price, told to the desk only: null for coaches and members.
    double? paidAmount,
    // Free, Paid, PartPaid, NotPaid, or NotRecorded: nobody wrote anything about its money.
    String? moneyState,
    // The coach is no longer in the gym: the sessions left go to the next coach (asked per member).
    @Default(false) bool coachLeft,
    // The member was removed from the gym and still owes (in the "still owe" list only).
    @Default(false) bool memberLeft,
  }) = _SessionPackageModel;

  factory SessionPackageModel.fromJson(Map<String, dynamic> json) =>
      _$SessionPackageModelFromJson(json);
}

/// One rule for "running low" on the coach, member and desk screens, the same one the API uses for
/// its renewal reminders: the last session, or 3 and fewer left of a package more than half used.
/// Someone who bought 4 and took one has only just paid.
extension SessionPackageBalance on SessionPackageModel {
  static const lowAt = 3;

  bool get isRunningLow =>
      remainingSessions > 0 &&
      remainingSessions <= lowAt &&
      remainingSessions < totalSessions &&
      (remainingSessions == 1 || totalSessions > 2 * remainingSessions);
}

// Billing endpoints disagree on the money shape: /me/packages returns
// `{ "amount": 150, "currency": "EGP" }` (MoneyDto), while the flat
// SessionPackageDto on /my-clients returns a raw number (150.0). Accept both
// so the same model works for trainer and trainee surfaces.
MoneyModel? _moneyFromJson(Object? value) {
  if (value == null) return null;
  if (value is num) {
    return MoneyModel(amount: value.toDouble());
  }
  if (value is Map<String, dynamic>) {
    return MoneyModel.fromJson(value);
  }
  return null;
}

Map<String, dynamic>? _moneyToJson(MoneyModel? value) => value?.toJson();

/// `{ "amount": <decimal>, "currency": "EGP" }` money envelope used across
/// billing responses (PRD /me endpoints). Currency is EGP only in MVP per
/// Founder Q10.
@freezed
class MoneyModel with _$MoneyModel {
  const factory MoneyModel({
    required double amount,
    @Default('EGP') String currency,
  }) = _MoneyModel;

  factory MoneyModel.fromJson(Map<String, dynamic> json) =>
      _$MoneyModelFromJson(json);
}

@freezed
class SessionPackageTemplateModel with _$SessionPackageTemplateModel {
  const factory SessionPackageTemplateModel({
    required String id,
    required String gymId,
    required String name,
    String? nameAr,
    required int sessionCount,
    required double totalPrice,
    required String currency,
    int? validityDays,
    @Default(true) bool isActive,
    DateTime? createdAt,
  }) = _SessionPackageTemplateModel;

  factory SessionPackageTemplateModel.fromJson(Map<String, dynamic> json) =>
      _$SessionPackageTemplateModelFromJson(json);
}

@freezed
class AssignPackageRequest with _$AssignPackageRequest {
  const factory AssignPackageRequest({
    required String memberId,
    required String trainerId,
    required String templateId,
  }) = _AssignPackageRequest;

  factory AssignPackageRequest.fromJson(Map<String, dynamic> json) =>
      _$AssignPackageRequestFromJson(json);
}
