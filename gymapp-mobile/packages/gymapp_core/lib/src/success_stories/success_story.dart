import '../constants/api_endpoints.dart';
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

  /// Only on the list the staff review: since when the member is with the gym, and how many sessions
  /// they took with a coach there.
  final DateTime? withGymSince;
  final int? sessionsTaken;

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
    this.withGymSince,
    this.sessionsTaken,
  });

  factory SuccessStoryModel.fromJson(Map<String, dynamic> json) => SuccessStoryModel(
        id: json['id']?.toString() ?? '',
        status: _status(json['status']?.toString()),
        goal: ProgressGoalType.tryParse(json['goal']?.toString()),
        weeks: (json['weeks'] as num?)?.toInt() ?? 0,
        weightChangeKg: (json['weightChangeKg'] as num?)?.toDouble(),
        displayName: json['displayName']?.toString(),
        isSameCoach: json['isSameCoach'] == true,
        beforePhotoUrl: json['beforePhotoUrl']?.toString() ?? '',
        afterPhotoUrl: json['afterPhotoUrl']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
        withGymSince: DateTime.tryParse(json['withGymSince']?.toString() ?? ''),
        sessionsTaken: (json['sessionsTaken'] as num?)?.toInt(),
      );

  bool get isLive => status == SuccessStoryStatus.pending || status == SuccessStoryStatus.approved;

  static SuccessStoryStatus _status(String? raw) => SuccessStoryStatus.values
      .firstWhere((s) => s.name == raw?.toLowerCase(), orElse: () => SuccessStoryStatus.pending);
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

  /// As long as the server takes.
  static const int longestReason = 300;

  /// Staff: the answer to a story.
  Future<void> decide(StoryDecision decision) => _client.post<Object?>(
        switch (decision.answer) {
          StoryAnswer.approved => ApiEndpoints.approveSuccessStory(decision.storyId),
          StoryAnswer.rejected => ApiEndpoints.rejectSuccessStory(decision.storyId),
          StoryAnswer.takenDown => ApiEndpoints.takeDownSuccessStory(decision.storyId),
        },
        data: decision.reason.isEmpty ? null : {'reason': decision.reason},
        parser: (data) => data,
      );
}

/// [takenDown] is for the owner and managers: members stop seeing a story they saw until now.
enum StoryAnswer { approved, rejected, takenDown }

/// What the staff decided about a story. The member reads [reason], when there is one.
class StoryDecision {
  final String storyId;
  final StoryAnswer answer;
  final String reason;

  StoryDecision(SuccessStoryModel story, this.answer, {this.reason = ''}) : storyId = story.id;
}
