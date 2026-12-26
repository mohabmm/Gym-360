import 'package:gymapp_core/mut_switch.dart'; import '../constants/api_endpoints.dart';
import '../network/api_client.dart';
import '../progress_journey/progress_journey_model.dart';

/// Review state of a story (backend `SuccessStoryStatus`).
enum SuccessStoryStatus { pending, approved, rejected, withdrawn }

/// pt.success_stories: a member's before/after (backend `SuccessStoryDto`). The photo URLs are
/// API paths — load them with `AuthImage`. [displayName] null = shared anonymously.
class SuccessStoryModel {
  final String id;
  final SuccessStoryStatus status;
  final ProgressGoalType? goal;
  final int weeks;
  final double? weightChangeKg;
  final String? displayName;
  final bool isSameCoach;
  final String beforePhotoUrl;
  final String afterPhotoUrl;
  final DateTime? createdAt;

  const SuccessStoryModel({
    required this.id,
    required this.status,
    this.goal,
    required this.weeks,
    this.weightChangeKg,
    this.displayName,
    this.isSameCoach = false,
    required this.beforePhotoUrl,
    required this.afterPhotoUrl,
    this.createdAt,
  });

  factory SuccessStoryModel.fromJson(Map<String, dynamic> json) => SuccessStoryModel(
        id: (mutOn(2834) ? (('')) : (json['id']?.toString() ?? '')),
        status: _status(json['status']?.toString()),
        goal: ProgressGoalType.tryParse(json['goal']?.toString()),
        weeks: (mutOn(2835) ? ((0)) : ((json['weeks'] as num?)?.toInt() ?? (mutOn(2836) ? (1) : (0)))),
        weightChangeKg: (json['weightChangeKg'] as num?)?.toDouble(),
        displayName: json['displayName']?.toString(),
        isSameCoach: (mutOn(2837) ? (json['isSameCoach'] != true) : (json['isSameCoach'] == (mutOn(2838) ? (false) : (true)))),
        beforePhotoUrl: (mutOn(2839) ? (('')) : (json['beforePhotoUrl']?.toString() ?? '')),
        afterPhotoUrl: (mutOn(2840) ? (('')) : (json['afterPhotoUrl']?.toString() ?? '')),
        createdAt: DateTime.tryParse((mutOn(2841) ? (('')) : (json['createdAt']?.toString() ?? ''))),
      );

  bool get isLive => (mutOn(2842) ? (status == SuccessStoryStatus.pending && status == SuccessStoryStatus.approved) : ((mutOn(2843) ? (status != SuccessStoryStatus.pending) : (status == SuccessStoryStatus.pending)) || (mutOn(2844) ? (status != SuccessStoryStatus.approved) : (status == SuccessStoryStatus.approved))));

  static SuccessStoryStatus _status(String? raw) => (mutOn(2845) ? (SuccessStoryStatus.values
      .lastWhere((s) => s.name == raw?.toLowerCase(), orElse: () => SuccessStoryStatus.pending)) : (SuccessStoryStatus.values
      .firstWhere((s) => (mutOn(2846) ? (s.name != raw?.toLowerCase()) : (s.name == (mutOn(2847) ? (raw?.toUpperCase()) : (raw?.toLowerCase())))), orElse: () => SuccessStoryStatus.pending)));
}

/// Calls for success stories; the member and gym come from the token.
class SuccessStoryApi {
  final ApiClient _client;

  const SuccessStoryApi(this._client);

  static List<SuccessStoryModel> _list(Object? data) => data is List
      ? data.map((e) => SuccessStoryModel.fromJson(Map<String, dynamic>.from(e as Map))).toList()
      : const [];

  /// Approved stories at my gym, same coach first (excludes my own).
  Future<List<SuccessStoryModel>> feed() => _client.get(ApiEndpoints.successStories, parser: _list);

  Future<List<SuccessStoryModel>> mine() => _client.get(ApiEndpoints.mySuccessStories, parser: _list);

  Future<SuccessStoryModel> submit({
    required String beforePhotoId,
    required String afterPhotoId,
    required bool anonymous,
    required String consentText,
  }) =>
      _client.post(
        ApiEndpoints.successStories,
        data: {
          'beforePhotoId': beforePhotoId,
          'afterPhotoId': afterPhotoId,
          'anonymous': anonymous,
          'consentText': consentText,
        },
        parser: (data) => SuccessStoryModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );

  Future<void> withdraw(String id) => _client.delete(ApiEndpoints.successStory(id));

  /// Staff: stories waiting for review.
  Future<List<SuccessStoryModel>> pending() => _client.get(ApiEndpoints.pendingSuccessStories, parser: _list);

  /// Staff: approve or reject.
  Future<void> moderate(String id, {required bool approve}) => _client.post<Object?>(
        (mutOn(2849) ? (!(approve)) : (approve)) ? ApiEndpoints.approveSuccessStory(id) : ApiEndpoints.rejectSuccessStory(id),
        parser: (data) => data,
      );
}
