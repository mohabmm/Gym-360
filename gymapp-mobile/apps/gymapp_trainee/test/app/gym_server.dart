import 'dart:async';

import 'package:dio/dio.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../exercise_progress_fixtures.dart';
import '../features/plan/plan_fixtures.dart';
import '../integration/helpers/mock_http_adapter.dart';
import '../integration/helpers/sample_payloads.dart';
import '../phone/session_fixtures.dart';

const _gym = GymId('gym-1');

/// What an answer function gives to say no.
class Refusal {
  final int status;
  final String code;

  const Refusal(this.status, this.code);
}

/// The gym's server as the member app sees it: one member, Mona, in the middle of a paid package
/// with Coach Omar. A test changes what is stored in [answers] (a null answers "not found") or
/// puts an address in [failing] to have it fail; [http] keeps everything the app sent.
class GymServer {
  final MockHttpAdapter http = MockHttpAdapter();

  /// What a GET of each address answers, or a function that makes the answer from the request.
  final Map<String, dynamic> answers = {
    ApiEndpoints.profile: member(),
    ApiEndpoints.featureFlagsMe: flags({for (final key in everyFlag) key: true}),
    ApiEndpoints.myPackages: {
      'items': [runningPackageJson(), ...finishedPackagesJson()],
    },
    ApiEndpoints.packageTemplates: [packageTemplate('t10', 10, 3000), packageTemplate('t20', 20, 5400)],
    ApiEndpoints.packageInterestMine: {'pending': false},
    ApiEndpoints.sessions: {
      'items': [for (final s in fiveLoggedSessions()) sessionJson(s)],
      'totalPages': 1,
    },
    ApiEndpoints.upcomingSessions: [sessionJson(bookedSession('next', _inTwoDays))],
    ApiEndpoints.gymSessionPolicy(_gym): {
      'gymId': 'gym-1',
      'cancellationWindowHours': 6,
      'noshowThreshold': 3,
      'noshowWindowDays': 30,
      'noshowAction': 'FlagOnly',
    },
    ApiEndpoints.weeklyAvailability: weekJson(),
    ApiEndpoints.myExerciseProgress: trialBoardJson(paid: true),
    ApiEndpoints.progressDashboard: Samples.progressDashboard(),
    ApiEndpoints.progressJourney: journeyJson(),
    ApiEndpoints.progressPhotos: [Samples.progressPhoto()],
    ApiEndpoints.myPlan: myPlanJson(),
    ApiEndpoints.myPlanProgress: {'daysPlanned': 4, 'daysDone': 1, 'weeksPlanned': 2},
    ApiEndpoints.waterLog: Samples.waterLog(),
    ApiEndpoints.foodLog: Samples.foodLog(),
    ApiEndpoints.exercises: [Samples.exercise()],
    ApiEndpoints.workoutLogs: [workoutLogJson()],
    ApiEndpoints.workoutAssignments: {
      'items': [
        {'id': 'a-1', 'trainerId': 'trainer-1', 'clientId': 'user-1', 'workoutId': 'workout-1', 'status': 'Active'},
      ],
    },
    ApiEndpoints.workoutById(const WorkoutId('workout-1')): Samples.workout(),
    ApiEndpoints.conversations: {
      'items': [Samples.conversation()],
    },
    ApiEndpoints.messages(const ConversationId('conv-1')): {
      'items': [Samples.message()],
    },
    ApiEndpoints.notifications: {
      'items': [notificationJson()],
    },
    ApiEndpoints.notificationsUnreadCount: {'unreadNotifications': 3, 'unreadMessages': 1},
    ApiEndpoints.notificationPreferences: {'preferences': <dynamic>[]},
    ApiEndpoints.consent: <dynamic>[],
    ApiEndpoints.gymAnnouncements(_gym): {
      'items': [
        {...Samples.announcement(), 'category': 'General', 'publishedAt': '2026-12-20T10:00:00Z'},
      ],
    },
    ApiEndpoints.gymClasses(_gym): [classJson()],
    ApiEndpoints.myCheckInHistory(_gym): [Samples.checkIn()],
    ApiEndpoints.myPayments: {
      'items': [paymentJson()],
    },
    ApiEndpoints.leaderboardByType(const LeaderboardType('attendance')): {...Samples.leaderboard(), 'type': 'attendance'},
    ApiEndpoints.trainerPublicProfile(const TrainerId('trainer-1')): Samples.trainerPublicProfile(),
    ApiEndpoints.gymTrainer(_gym, const TrainerId('trainer-1')): {
      'trainerId': 'trainer-1',
      'firstName': 'Omar',
      'lastName': 'Hassan',
      'bio': '10 سنين مع المبتدئين',
      'specializations': ['نزول وزن'],
    },
    ApiEndpoints.gymBranding(_gym): {'gymId': 'gym-1', 'primaryColor': '#0E7490'},
    ApiEndpoints.sessionById(const SessionId('s3')): sessionDetailJson('s3'),
  };

  /// What anything else than a GET answers, by method and address ('POST /…'); an empty yes by default.
  final Map<String, dynamic> replies = {
    'POST ${ApiEndpoints.login}': {...Samples.authResponse(), 'user': member()},
  };

  /// Addresses that answer with this status instead (any method).
  final Map<String, int> failing = {};

  /// The server's own code for a failing address.
  final Map<String, String> codes = {};

  /// Nothing reaches the server: the phone has no net.
  bool offline = false;

  final Map<String, Completer<void>> _held = {};

  /// [method] on [path] gets no answer until the returned function is called.
  void Function() hold(String method, String path) {
    final answer = _held['$method $path'] = Completer<void>();
    return () {
      _held.remove('$method $path');
      answer.complete();
    };
  }

  GymServer() {
    http.delay = (request) => _held['${request.method} ${request.path}']?.future;
    http.onAny(respond: (request) {
      if (offline) {
        throw DioException.connectionError(requestOptions: RequestOptions(path: request.path), reason: 'no net');
      }
      final failure = failing[request.path];
      if (failure != null) {
        return http.error(failure, code: codes[request.path] ?? 'ERROR', message: 'An unexpected error occurred.');
      }
      if (request.method != 'GET') return http.ok(replies['${request.method} ${request.path}'] ?? <String, dynamic>{});
      final stored = answers[request.path];
      final answer = stored is Function ? stored(request) : stored;
      if (answer is Refusal) return http.error(answer.status, code: answer.code);
      return answer == null ? http.error(404, code: 'NOT_FOUND') : http.ok(answer);
    });
  }

  /// The bodies the app sent to [path] with [method], in order.
  List<dynamic> sent(String method, String path) =>
      [for (final r in http.recorded) if (r.method == method && r.path == path) r.body];

  /// [path] fails with [status] and the server's [code].
  void refuse(String path, int status, [String? code]) {
    failing[path] = status;
    if (code != null) codes[path] = code;
  }

  /// [path] answers again.
  void recover(String path) => failing.remove(path);

  /// Every address answers with an error of the server's own.
  void breakDown() => failing.addAll({for (final path in answers.keys) if (!_neededToSignIn.contains(path)) path: 500});

  static const _neededToSignIn = {ApiEndpoints.profile, ApiEndpoints.featureFlagsMe};

  /// How many times [path] was read.
  int reads(String path) => sent('GET', path).length;
}

final _inTwoDays = DateTime.now().add(const Duration(days: 2));

/// Every feature the member app knows about.
final everyFlag = {
  ...FeatureFlagKeys.ptModuleDefaults,
  FeatureFlagKeys.ptSuccessStories,
  FeatureFlagKeys.ptCoachRatings,
  FeatureFlagKeys.gymMemberships,
  FeatureFlagKeys.gymAttendance,
  FeatureFlagKeys.gymFinance,
  FeatureFlagKeys.classes,
  FeatureFlagKeys.schedulingBooking,
  FeatureFlagKeys.trainingWorkouts,
  FeatureFlagKeys.nutrition,
  FeatureFlagKeys.progressPhotos,
  FeatureFlagKeys.progressInBody,
  FeatureFlagKeys.gamificationStreaks,
  FeatureFlagKeys.communicationChat,
  FeatureFlagKeys.communicationAnnouncements,
  FeatureFlagKeys.gamificationMemberLeaderboard,
};

/// The answer of `GET feature-flags/me`.
Map<String, dynamic> flags(Map<String, bool> values) =>
    FeatureFlags(values: values, preset: 'business', origin: FeatureFlagsOrigin.server).toJson();

/// A small PT gym: only what the first version ships with.
Map<String, dynamic> ptGymFlags() => flags({for (final key in FeatureFlagKeys.ptModuleDefaults) key: true});

Map<String, dynamic> member() => {
      ...Samples.user(),
      'role': 'Trainee',
      'memberNumber': '100245',
      'gymMemberships': [
        {
          'gymId': 'gym-1',
          'gymName': 'Test Gym',
          'memberNumber': '100245',
          'isActive': true,
          'assignedTrainerId': 'trainer-1',
          'assignedTrainerName': 'Omar',
        },
      ],
    };

/// 10 sessions with Coach Omar, 7 left.
Map<String, dynamic> runningPackageJson() => {
      ...Samples.sessionPackage(),
      'trainerName': 'Omar',
      'packageName': '10 Sessions',
      'totalPrice': 3000,
      'assignedAt': '2026-10-20T10:00:00Z',
      'expiryDate': null,
    };

/// The free trial and the first package she used up.
List<Map<String, dynamic>> finishedPackagesJson() => [
      {...runningPackageJson(), 'id': 'pkg-0', 'remainingSessions': 0, 'status': 'Exhausted', 'assignedAt': '2026-08-01T10:00:00Z'},
      trialPackageJson(),
    ];

/// The free trial, used up.
Map<String, dynamic> trialPackageJson() => {
      ...runningPackageJson(),
      'id': 'trial-1',
      'packageName': null,
      'isTrial': true,
      'totalPrice': 0,
      'totalSessions': 3,
      'remainingSessions': 0,
      'status': 'Exhausted',
      'assignedAt': '2026-07-01T10:00:00Z',
    };

Map<String, dynamic> packageTemplate(String id, int sessions, num price) => {
      'id': id,
      'gymId': 'gym-1',
      'name': '$sessions Sessions',
      'sessionCount': sessions,
      'totalPrice': price,
      'currency': 'EGP',
      'validityDays': 60,
      'isActive': true,
    };

/// A payment as `GET billing/me/payments` sends it.
Map<String, dynamic> paymentJson({String id = 'pay-1', String status = 'Completed'}) => {
      'id': id,
      'receiptNumber': 'R-1',
      'amount': {'amount': 3000, 'currency': 'EGP'},
      'paymentMethod': 'Cash',
      'purpose': 'SessionPackage',
      'status': status,
      'paidAt': '2026-10-20T10:00:00Z',
    };

Map<String, dynamic> notificationJson({String id = 'notif-1', String type = 'SessionReminder', bool isRead = false, String? route}) => {
      ...Samples.notification(),
      'id': id,
      'titleAr': 'تذكير بالحصة',
      'bodyAr': 'حصتك بعد ساعة.',
      'type': type,
      'isRead': isRead,
      if (route != null) 'data': {'route': route},
    };

/// A session the coach logged for her (the server never sends the workout's name).
Map<String, dynamic> workoutLogJson({String id = 'log-1', int sets = 1}) => {
      'id': id,
      'userId': 'user-1',
      'gymId': 'gym-1',
      'workoutId': 'workout-1',
      'date': '2026-11-08',
      'startedAt': '2026-11-08T18:30:00Z',
      'durationMinutes': 55,
      'sets': [
        for (var i = 1; i <= sets; i++) {'exerciseId': 'ex-1', 'exerciseName': 'Bench Press', 'setNumber': i, 'reps': 10, 'weight': 60},
      ],
      'muscleGroupsWorked': ['Chest'],
    };

/// A class that runs every day of the week she may look at (its day is not named).
Map<String, dynamic> classJson({int booked = 12}) => {
      'id': 'class-1',
      'gymId': 'gym-1',
      'name': 'HIIT',
      'trainerId': 'trainer-1',
      'trainerName': 'Omar',
      'schedule': {'dayOfWeek': '', 'startTime': '19:00:00', 'durationMinutes': 45, 'isRecurring': true},
      'capacity': 20,
      'bookedCount': booked,
      'waitlistEnabled': true,
      'status': 'Active',
    };

/// Coach Omar's week from today: today off, tomorrow blocked, then a day with a free, a taken
/// and one of her own times.
Map<String, dynamic> weekJson() {
  Map<String, dynamic> day(int offset, {bool off = false, String? blocked, List<Map<String, dynamic>> slots = const []}) => {
        'date': DateTime.now().add(Duration(days: offset)).toIso8601String().split('T').first,
        'dayOfWeek': '',
        'isOffDay': off,
        'isBlocked': blocked != null,
        'blockedReason': blocked,
        'slots': slots,
      };
  Map<String, dynamic> slot(String hour, String status) => {'startTime': '$hour:00:00', 'endTime': '$hour:59:00', 'status': status};
  return {
    'trainerId': 'trainer-1',
    'gymId': 'gym-1',
    'startDate': '2026-12-01',
    'endDate': '2026-12-07',
    'sessionDurationMinutes': 60,
    'bufferMinutes': 0,
    'days': [
      day(0, off: true),
      day(1, blocked: 'سفر'),
      day(2, slots: [slot('17', 'Available'), slot('18', 'BookedByOther'), slot('19', 'BookedByMe')]),
    ],
  };
}

/// Two weigh-ins by the coach: 80 kg, then 77.5 kg.
Map<String, dynamic> journeyJson() => {
      'userId': 'user-1',
      'entries': [weighIn('2026-11-01', 80).toJson(), weighIn('2026-12-01', 77.5).toJson()],
    };

/// One of her sessions with Coach Omar as the server lists it.
Map<String, dynamic> sessionJson(SessionModel session) =>
    {...session.toJson(), 'gymId': 'gym-1', 'memberId': 'user-1', 'trainerId': 'trainer-1'};

/// One session in full.
Map<String, dynamic> sessionDetailJson(String id, {String status = 'Completed', DateTime? at}) => {
      ...sessionJson(loggedSession(id, at ?? DateTime(2026, 11, 8, 18, 30))),
      'status': status,
      'exerciseLogs': <dynamic>[],
    };
