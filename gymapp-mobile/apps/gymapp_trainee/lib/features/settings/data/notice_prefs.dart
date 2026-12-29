import 'package:gymapp_core/gymapp_core.dart';

/// The notices a member can silence on the phone, grouped as he meets them. [serverTypes] are the
/// kinds the server sends for them. What is about his account or asks him about a session is in no
/// group: it always comes.
enum MemberNotices {
  sessions(['SessionReminder', 'SessionRecap']),
  plans(
    ['TrainingPlan', 'TrialRecap', 'MealPlan', 'WorkoutAssigned'],
    onlyWith: [
      FeatureFlagKeys.ptTrainingPlan,
      FeatureFlagKeys.ptTrialRecap,
      FeatureFlagKeys.nutrition,
      FeatureFlagKeys.trainingWorkouts,
    ],
  ),
  packages(['PackageOpened', 'PackageLow', 'PaymentReceived', 'MembershipExpiry']),
  afterTrial(['TrialFollowUp'], onlyWith: [FeatureFlagKeys.ptTrialFollowUps]),
  wins(
    ['Achievement', 'StreakMilestone', 'FirstMonthChallenge', 'SuccessStory'],
    onlyWith: [
      FeatureFlagKeys.gamificationStreaks,
      FeatureFlagKeys.memFirstMonthChallenge,
      FeatureFlagKeys.ptSuccessStories,
    ],
  ),
  announcements(['Announcement'], onlyWith: [FeatureFlagKeys.communicationAnnouncements]),
  messages(['Message'], onlyWith: [FeatureFlagKeys.communicationChat]);

  final List<String> serverTypes;

  /// The gym features that send them; any one is enough. Empty: every gym sends them.
  final List<String> onlyWith;

  const MemberNotices(this.serverTypes, {this.onlyWith = const []});

  bool isSentIn(bool Function(String feature) gymHas) => onlyWith.isEmpty || onlyWith.any(gymHas);
}

/// The member's choices as the server keeps them.
class NoticePrefs {
  final Map<String, bool> _pushByType;

  /// Sent back unchanged with every save: the server replaces them each time.
  final Object? _quietFrom;
  final Object? _quietTo;

  const NoticePrefs._(this._pushByType, this._quietFrom, this._quietTo);

  factory NoticePrefs.fromJson(Map<String, dynamic> json) => NoticePrefs._(
        {
          for (final p in (json['preferences'] as List? ?? const []))
            '${(p as Map)['notificationType']}': p['pushEnabled'] != false,
        },
        json['quietHoursStart'],
        json['quietHoursEnd'],
      );

  /// On unless the member switched it off (the server's own default).
  bool isOn(MemberNotices notices) => notices.serverTypes.every((type) => _pushByType[type] ?? true);

  NoticePrefs withSwitched(MemberNotices notices, bool on) => NoticePrefs._(
        {..._pushByType, for (final type in notices.serverTypes) type: on},
        _quietFrom,
        _quietTo,
      );

  /// What to save after [changed] was switched. The list in the app keeps every notice: the switch
  /// is about the phone.
  Map<String, dynamic> toSave(MemberNotices changed, {required String? gymId}) => {
        if (gymId != null) 'gymId': gymId,
        'preferences': [
          for (final type in changed.serverTypes)
            {'notificationType': type, 'pushEnabled': isOn(changed), 'inAppEnabled': true},
        ],
        'quietHoursStart': _quietFrom,
        'quietHoursEnd': _quietTo,
      };
}
