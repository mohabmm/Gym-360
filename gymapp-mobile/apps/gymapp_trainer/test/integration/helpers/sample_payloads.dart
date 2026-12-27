/// Canned JSON payloads shaped like the real BE responses.
/// Every trainer-app integration test pulls shapes from here so model
/// contracts stay in one place.
class Samples {
  Samples._();

  static Map<String, dynamic> trainerUser() => {
        'id': 'trainer-1',
        'email': 'coach@test.local',
        'firstName': 'Omar',
        'lastName': 'Hassan',
        'phone': '+201000000001',
        'role': 'Trainer',
        'gender': 'Male',
        'status': 'Active',
        'gymId': 'gym-1',
        'gymName': 'Tameeni Test Gym',
        'gymMemberships': [
          {
            'id': 'mem-1',
            'gymId': 'gym-1',
            'gymName': 'Tameeni Test Gym',
            'membershipType': 'TrainerStaff',
            'status': 'Active',
          },
          {
            'id': 'mem-2',
            'gymId': 'gym-2',
            'gymName': 'Rasan Downtown',
            'membershipType': 'TrainerStaff',
            'status': 'Active',
          },
        ],
      };

  static Map<String, dynamic> clientUser({String id = 'client-1'}) => {
        'id': id,
        'email': 'mona@test.local',
        'firstName': 'Mona',
        'lastName': 'Ali',
        'role': 'Member',
        'status': 'Active',
        'gymId': 'gym-1',
        'goals': ['WeightLoss', 'Toning'],
      };

  static Map<String, dynamic> authResponse() => {
        'accessToken': 'new-access-token',
        'refreshToken': 'new-refresh-token',
        'user': {
          ...trainerUser(),
          'role': 'Trainer',
        },
        'expiresAt': '2026-05-16T10:00:00.000Z',
      };

  static Map<String, dynamic> session({
    String id = 'session-1',
    String status = 'Scheduled',
  }) =>
      {
        'id': id,
        'gymId': 'gym-1',
        'trainerId': 'trainer-1',
        'memberId': 'client-1',
        'scheduledAt': '2026-04-20T09:00:00.000Z',
        'durationMinutes': 60,
        'sessionType': 'PersonalTraining',
        'status': status,
        'isRecurring': false,
        'createdAt': '2026-04-10T08:00:00.000Z',
      };

  /// `WorkoutDto`: a list names how many exercises a workout has, not which.
  static Map<String, dynamic> workoutInList({String id = 'workout-1'}) => {
        'id': id,
        'trainerId': 'trainer-1',
        'gymId': 'gym-1',
        'name': 'Push Day A',
        'nameAr': 'يوم الدفع أ',
        'description': 'Chest + triceps',
        'estimatedDurationMinutes': 55,
        'targetMuscleGroups': ['Chest'],
        'isTemplate': false,
        'exerciseCount': 2,
        'createdAt': '2026-04-10T08:00:00',
        'updatedAt': '2026-04-10T08:00:00',
      };

  /// `WorkoutDetailDto`: a bench press on a rep range with a weight, then a timed plank.
  static Map<String, dynamic> workout() => {
        ...workoutInList()..remove('exerciseCount'),
        'exercises': [
          {
            'id': 'we-1',
            'exerciseId': 'ex-1',
            'orderIndex': 0,
            'sets': 4,
            'reps': '8-12',
            'weight': 60.0,
            'durationSeconds': null,
            'restSeconds': 90,
            'notes': 'Slow down',
            'supersetGroupId': 'super-1',
          },
          {
            'id': 'we-2',
            'exerciseId': 'ex-2',
            'orderIndex': 1,
            'sets': 3,
            'reps': '1',
            'weight': null,
            'durationSeconds': 45,
            'restSeconds': 30,
            'notes': null,
            'supersetGroupId': null,
          },
        ],
      };

  static Map<String, dynamic> exercise({String id = 'ex-1'}) => {
        'id': id,
        'name': 'Bench Press',
        'nameAr': 'ضغط بنش',
        'muscleGroups': ['Chest'],
        'equipment': 'Barbell',
        'category': 'Strength',
        'scope': 'Global',
        'isActive': true,
      };

  /// `ProgramDetailDto`: two weeks, trained on the first Monday only.
  static Map<String, dynamic> program() => {
        'id': 'prog-1',
        'trainerId': 'trainer-1',
        'gymId': 'gym-1',
        'name': '8-Week Strength',
        'nameAr': null,
        'description': 'Heavy basics',
        'durationWeeks': 2,
        'isTemplate': false,
        'weeks': [
          {
            'weekNumber': 1,
            'theme': null,
            'dayWorkouts': [
              {'dayOfWeek': 'Monday', 'workoutId': 'workout-1'},
            ],
          },
          {'weekNumber': 2, 'theme': null, 'dayWorkouts': <Object>[]},
        ],
        'createdAt': '2026-04-10T08:00:00',
        'updatedAt': '2026-04-10T08:00:00',
      };

  /// `AvailabilityResponse`: Sunday 10 to 12 and Monday evening, one day off.
  static Map<String, dynamic> availability() => {
        'trainerId': 'trainer-1',
        'gymId': 'gym-1',
        'sessionDurationMinutes': 45,
        'bufferMinutes': 10,
        'weeklySlots': [
          {'dayOfWeek': 'sunday', 'startTime': '10:00:00', 'endTime': '12:00:00'},
          {'dayOfWeek': 'monday', 'startTime': '18:00:00', 'endTime': '21:30:00'},
        ],
        'blockedDates': [
          {'date': '2027-03-05', 'reason': null, 'autoNotifyClients': true},
        ],
        'updatedAt': '2026-12-01T08:00:00',
      };

  static Map<String, dynamic> conversation() => {
        'id': 'conv-1',
        'gymId': 'gym-1',
        'type': 'Direct',
        'participants': [
          {
            'userId': 'trainer-1',
            'name': 'Coach Omar',
            'photoUrl': null,
            'role': 'Trainer',
          },
          {
            'userId': 'client-1',
            'name': 'Mona Ali',
            'photoUrl': null,
            'role': 'Member',
          },
        ],
        'unreadCount': 2,
        'createdAt': '2026-04-15T10:00:00.000Z',
        'updatedAt': '2026-04-15T18:00:00.000Z',
        'lastMessageAt': '2026-04-15T18:00:00.000Z',
        'lastMessage': message(),
      };

  static Map<String, dynamic> message() => {
        'id': 'msg-1',
        'conversationId': 'conv-1',
        'senderId': 'client-1',
        'senderName': 'Mona Ali',
        'senderPhotoUrl': null,
        'content': 'Thanks coach!',
        'mediaUrl': null,
        'mediaType': 'None',
        'isRead': false,
        'readAt': null,
        'sentAt': '2026-04-15T18:00:00.000Z',
      };

  static Map<String, dynamic> bodyMetric() => {
        'id': 'bm-1',
        'userId': 'client-1',
        'gymId': 'gym-1',
        'date': '2026-04-15',
        'weight': 72.5,
        'weightUnit': 'kg',
        'source': 'SelfReported',
        'loggedBy': 'client-1',
        'createdAt': '2026-04-15T08:00:00.000Z',
      };

  static Map<String, dynamic> sessionPackage() => {
        'id': 'pkg-1',
        'gymId': 'gym-1',
        'memberId': 'client-1',
        'trainerId': 'trainer-1',
        'templateId': 'tpl-1',
        'totalSessions': 10,
        'remainingSessions': 7,
        'usedSessions': 3,
        'price': 3000.0,
        'currency': 'EGP',
        'status': 'Active',
        'startDate': '2026-04-01T00:00:00.000Z',
        'expiryDate': '2026-07-01T00:00:00.000Z',
      };

  static Map<String, dynamic> clientNote() => {
        'id': 'note-1',
        'content': 'Client has right-shoulder tightness',
        'createdAt': '2026-04-10T14:00:00.000Z',
      };

  static Map<String, dynamic> trainerEarnings() => {
        'totalSessions': 24,
        'totalEarningsEgp': 4800.0,
        'currency': 'EGP',
        'records': [
          {
            'sessionId': 'session-1',
            'memberId': 'client-1',
            'rateApplied': 200.0,
            'currency': 'EGP',
            'earnedAt': '2026-04-10T10:00:00.000Z',
          },
        ],
      };

  /// `TrainerPublicProfileResponse`: approved testimonials only, with no name on them.
  static Map<String, dynamic> trainerPublicProfile() => {
        'trainerId': 'trainer-1',
        'gymId': 'gym-1',
        'displayRating': 4.7,
        'coachOfTheMonthCount': 2,
        'testimonials': [
          {'id': 'tst-1', 'commentText': 'Great coach!', 'isApproved': true, 'createdAt': '2026-04-10T10:00:00'},
        ],
      };

  static Map<String, dynamic> planFeatures() => {
        'gymId': 'gym-1',
        'planCode': 'pro',
        'planName': 'Pro',
        'memberLimit': 500,
        'trainerLimit': 10,
        'staffLimit': 5,
        'features': [
          {
            'featureCode': 'remote_workouts',
            'featureName': 'Remote workouts',
            'isEnabled': true,
            'limitValue': null,
            'isOverridden': false,
          },
          {
            'featureCode': 'meal_plans',
            'featureName': 'Meal plans',
            'isEnabled': true,
            'limitValue': null,
            'isOverridden': false,
          },
          {
            'featureCode': 'broadcasts',
            'featureName': 'Broadcasts',
            'isEnabled': true,
            'limitValue': null,
            'isOverridden': false,
          },
        ],
      };

  /// A plan just saved for the client, with no days in it.
  static Map<String, dynamic> trainingPlan() => {
        'summary': {
          'id': 'plan-1',
          'traineeId': 'client-1',
          'trainerId': 'trainer-1',
          'name': 'Full body',
          'goal': 'GeneralFitness',
          'durationWeeks': 1,
          'daysPerWeek': 1,
          'workoutCount': 1,
          'startDate': '2026-12-01',
          'status': 'Active',
          'version': 1,
          'updatedAt': '2026-12-01T08:00:00Z',
        },
        'document': {'schemaVersion': 1, 'weeks': <Object>[]},
      };
}
