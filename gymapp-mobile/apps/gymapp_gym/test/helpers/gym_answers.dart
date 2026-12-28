import 'package:gymapp_core/gymapp_core.dart';

import '../integration/helpers/test_api_client.dart';
import 'desk_server.dart';

/// The member and the coach every list of [gymAnswers] is about.
const kMemberId = 'member-1';
const kCoachId = 'coach-1';
const kClassId = 'class-1';

/// The names and texts people type into the system, in one language: with them all in the
/// screen's own language, any other language left on the screen was put there by the app.
class GymWords {
  final String member, memberLast, coach, coachLast, gym, package, text, place;

  const GymWords._(this.member, this.memberLast, this.coach, this.coachLast, this.gym, this.package, this.text, this.place);

  static const arabic = GymWords._('منى', 'علي', 'عمر', 'سعيد', 'جيم التجمع', 'باقة الصيف', 'كلام مكتوب', 'القاهرة');
  static const english = GymWords._('Mona', 'Ali', 'Omar', 'Said', 'Downtown Gym', 'Summer pack', 'Some words', 'Cairo');

  String get memberName => '$member $memberLast';
  String get coachName => '$coach $coachLast';
}

typedef Json = Map<String, Object?>;

/// A whole gym behind the desk app: every list has one row, in the shape the API's own DTOs
/// have. Registered last, so an answer a test gave before wins.
void gymAnswers(DeskServer server, GymWords words) {
  _people(server, words);
  _money(server, words);
  _followUps(server, words);
  _gym(server, words);
  _extras(server, words);
}

/// The rows of the lists below. A test about another row changes what differs:
/// `{...memberJson(words), 'isFrozen': true}`.
Json memberJson(GymWords w) => {
      'memberId': kMemberId,
      'gymId': kGymId,
      'section': null,
      'memberNumber': '1042',
      'joinedAt': '2026-11-01T10:00:00Z',
      'firstName': w.member,
      'lastName': w.memberLast,
      'email': 'mona@gym.eg',
      'phoneNumber': '+201001234567',
      'profilePhotoUrl': null,
      'role': 'trainee',
      'status': 'Active',
      'isFrozen': false,
      'nationalId': '29801011234567',
    };

Json coachJson(GymWords w) => {
      'trainerId': kCoachId,
      'gymId': kGymId,
      'firstName': w.coach,
      'lastName': w.coachLast,
      'email': 'omar@gym.eg',
      'phoneNumber': '+201112223334',
      'status': 'Approved',
    };

Json packageJson(GymWords w) => {
      'id': 'pkg-1',
      'gymId': kGymId,
      'trainerId': kCoachId,
      'memberId': kMemberId,
      'templateId': 'tpl-1',
      'name': w.package,
      'totalSessions': 12,
      'remainingSessions': 3,
      'pricePerSession': 150,
      'totalPrice': 1800,
      'currency': 'EGP',
      'status': 'Active',
      'expiresAt': null,
      'usageHistory': <Object>[],
      'assignedBy': kDeskId,
      'createdAt': '2026-12-01T09:00:00Z',
      'isTrial': false,
      'memberName': w.memberName,
    };

/// One line of a package's account, as GET /billing/packages/{id}/payments sends it.
Json packagePaymentJson(GymWords w) => {
      'id': 'pay-1',
      'amount': 500,
      'currency': 'EGP',
      'paymentMethod': 'Cash',
      'status': 'Completed',
      'paidAt': '2026-12-20T10:00:00Z',
      'recordedByName': w.coachName,
      'voidReason': null,
      'voidedAt': null,
      'voidedByName': null,
    };

Json paymentJson(GymWords w) => {
      'id': 'pay-1',
      'gymId': kGymId,
      'memberId': kMemberId,
      'amount': 1800,
      'currency': 'EGP',
      'paymentMethod': 'Cash',
      'purpose': 'SessionPackage',
      'status': 'Completed',
      'receiptNumber': 'R-1',
      'recordedBy': kDeskId,
      'paidAt': '2026-12-20T10:00:00Z',
      'createdAt': '2026-12-26T09:00:00Z',
      'memberName': w.memberName,
    };

Json templateJson(GymWords w) => {
      'id': 'tpl-1',
      'gymId': kGymId,
      'name': w.package,
      'sessionCount': 12,
      'pricePerSession': 150,
      'totalPrice': 1800,
      'currency': 'EGP',
      'validityDays': 40,
      'isActive': true,
    };

/// GymResponse, with the contact and the address nested as the API sends them.
Json gymJson(GymWords w) => {
      'id': kGymId,
      'ownerId': 'owner-1',
      'name': w.gym,
      'description': null,
      'address': {'street': w.text, 'city': w.place, 'state': w.place, 'zipCode': '11835', 'country': w.place},
      'contact': {'phone': '+20221234567', 'email': 'hello@gym.eg'},
      'gymCode': 'G1',
      'status': 'Active',
      'paymentStatus': 'Paid',
      'amenities': [w.text],
      'branding': null,
      'createdAt': '2026-01-01T00:00:00Z',
      'updatedAt': '2026-01-01T00:00:00Z',
    };

void _people(DeskServer server, GymWords w) {
  final member = memberJson(w);
  server
    ..answersGet(ApiEndpoints.gymMembers(kGym), [member])
    ..answersGet(ApiEndpoints.gymMemberById(kGym, const MemberId(kMemberId)), member)
    ..answersGet(ApiEndpoints.gymTrainers(kGym), [coachJson(w)])
    ..answersGet(ApiEndpoints.gymStaff(kGym), [
      for (final role in ['Owner', 'Manager', 'Receptionist'])
        {'id': 's-$role', 'gymId': kGymId, 'userId': 'u-$role', 'role': role, 'firstName': w.coach, 'lastName': w.coachLast, 'email': 'a@gym.eg'},
    ]);
}

void _money(DeskServer server, GymWords w) {
  server
    ..answersGet(ApiEndpoints.sessionPackages, [packageJson(w)])
    ..answersGet(ApiEndpoints.packagePayments(const SessionPackageId('pkg-1')), <Object>[])
    ..answersGet(ApiEndpoints.finishedPackages, <Object>[])
    ..answersGet(ApiEndpoints.packageTemplates, [templateJson(w), {...templateJson(w), 'id': 'tpl-2', 'isActive': false}])
    ..answersGet(ApiEndpoints.billingMemberPayments(const MemberId(kMemberId)), [paymentJson(w)])
    ..answersGet(ApiEndpoints.revenue, {'totalRevenue': 182500, 'currency': 'EGP'})
    ..answersGet(ApiEndpoints.payments, {
      'items': [paymentJson(w), {...paymentJson(w), 'id': 'pay-2', 'status': 'Voided'}],
      'page': 1,
      'pageSize': 100,
      'totalCount': 2,
      'totalPages': 1,
    });
}

void _followUps(DeskServer server, GymWords w) {
  const numbers = {'trialsFinished': 9, 'trialsConverted': 6, 'conversionRate': 66.6, 'renewals': 12, 'newPaidPackages': 14, 'sessionsLogged': 34};
  server
    ..answersGet(ApiEndpoints.trialsNotConverted, [
      {
        'packageId': 'trial-1',
        'memberId': kMemberId,
        'memberName': w.memberName,
        'trainerName': w.coachName,
        'finishedAt': '2026-12-06T10:00:00Z',
        'daysSinceFinished': 21,
        'conversionWindowClosed': true,
      },
    ])
    ..answersGet(ApiEndpoints.packageInterest, [
      {
        'id': 'lead-1',
        'memberId': kMemberId,
        'memberName': w.memberName,
        'memberPhone': '+201001234567',
        'trainerId': kCoachId,
        'trainerName': w.coachName,
        'source': 'Renewal',
        'requestedSessions': 12,
        'requestedPackageName': w.package,
        'state': 'pending',
        'createdAt': '2026-12-02T18:30:00Z',
      },
    ])
    ..answersGet(ApiEndpoints.sessionsForReview, [
      {
        'id': 'session-1',
        'gymId': kGymId,
        'trainerId': kCoachId,
        'memberId': kMemberId,
        'scheduledAt': '2026-12-20T17:00:00Z',
        'durationMinutes': 60,
        'sessionType': 'PersonalTraining',
        'focus': w.text,
        'status': 'Completed',
        'createdAt': '2026-12-20T18:00:00Z',
        'memberConfirmation': 'Disputed',
      },
    ])
    ..answersGet(ApiEndpoints.ptDashboard, {
      'totals': {...numbers, 'activeTrials': 3, 'notConvertedTrials': 1},
      'coaches': [
        {...numbers, 'trainerId': kCoachId, 'trainerName': w.coachName},
      ],
    });
}

void _gym(DeskServer server, GymWords w) {
  server
    ..answersGet(ApiEndpoints.gymById(kGym), gymJson(w))
    ..answersGet(ApiEndpoints.gymBranding(kGym), {'logoUrl': null, 'primaryColor': '#C41E3A', 'secondaryColor': '#1A1A1A'})
    ..answersGet(ApiEndpoints.gymSections(kGym), [
      {'id': 'sec-1', 'sectionType': 'Mixed', 'name': w.text, 'isActive': true},
    ])
    ..answersGet(ApiEndpoints.gymSeasonalHours(kGym), [
      {
        'id': 'season-1',
        'name': w.text,
        'startDate': '2026-02-18',
        'endDate': '2026-03-19',
        'isActive': true,
        'daySchedules': [
          {'dayOfWeek': 'Sunday', 'openTime': '10:00:00', 'closeTime': '02:00:00', 'isClosed': false},
        ],
      },
    ])
    ..answersGet(ApiEndpoints.gymSessionPolicy(kGym), {
      'cancellationWindowHours': 12,
      'noshowThreshold': 3,
      'noshowWindowDays': 30,
      'noshowAction': 'FlagOnly',
    })
    ..answersGet(ApiEndpoints.kioskPin(kGym), {'isSet': true, 'hash': 'hash'})
    ..answersGet(ApiEndpoints.gymTestingMode(kGym), {'enabled': false})
    ..answersGet(ApiEndpoints.notifications, {'items': <Object>[], 'totalCount': 0})
    ..answersGet(ApiEndpoints.notificationsUnreadCount, {'unreadNotifications': 0})
    ..answersGet(ApiEndpoints.notificationPreferences, {'preferences': <Object>[]})
    ..answersGet(ApiEndpoints.gymAnalyticsByGym(kGym), {
      'gymId': kGymId,
      'totalMembers': 418,
      'totalTrainers': 9,
      'totalStaff': 4,
      'totalClasses': 6,
      'checkInsToday': 57,
      'checkInsThisWeek': 300,
      'checkInsThisMonth': 1200,
      'activeBookings': 3,
      'memberGrowth': <Object>[],
    })
    ..answersGet(ApiEndpoints.gymPeakHoursByGym(kGym), {
      'buckets': [
        {'dayOfWeek': 0, 'hour': 18, 'count': 40},
        {'dayOfWeek': 6, 'hour': 9, 'count': 10},
      ],
    });
}

void _extras(DeskServer server, GymWords w) {
  final exercise = {
    'id': 'e-1',
    'name': w.text,
    'nameAr': null,
    'description': w.text,
    'muscleGroups': ['Legs'],
    'equipment': 'None',
    'category': 'Strength',
    'scope': 'GymSpecific',
    'isActive': true,
  };
  final gymClass = {
    'id': kClassId,
    'gymId': kGymId,
    'name': w.text,
    'description': null,
    'trainerId': kCoachId,
    'trainerName': w.coachName,
    'schedule': {'dayOfWeek': 'monday', 'startTime': '18:30:00', 'durationMinutes': 60, 'isRecurring': true},
    'capacity': 12,
    'waitlistEnabled': true,
    'status': 'Active',
    'bookedCount': 9,
    'createdAt': '2026-12-01T09:00:00Z',
  };
  server
    ..answersGet(ApiEndpoints.exercises, [exercise])
    ..answersGet(ApiEndpoints.customExercises, [exercise])
    ..answersGet(ApiEndpoints.gymClasses(kGym), [gymClass])
    ..answersGet(ApiEndpoints.gymClassById(kGym, const ClassId(kClassId)), gymClass)
    ..answersGet(ApiEndpoints.gymClassAttendance(kGym, const ClassId(kClassId)), <Object>[])
    ..answersGet(ApiEndpoints.checkInHistory(kGym), [
      for (final method in ['QR', 'MemberNumber', 'Manual'])
        {
          'id': 'c-$method',
          'gymId': kGymId,
          'memberId': kMemberId,
          'method': method,
          'checkedInAt': DateTime.now().toUtc().toIso8601String(),
          'memberName': w.memberName,
          'memberNumber': '1042',
        },
    ])
    ..answersGet(ApiEndpoints.gymAnnouncements(kGym), {
      'items': [
        for (final category in ['General', 'Offer', 'Schedule', 'Maintenance'])
          {'id': 'a-$category', 'gymId': kGymId, 'title': w.text, 'content': w.text, 'category': category, 'targetAudience': 'All', 'createdBy': kDeskId},
      ],
    });
  _boards(server, w);
}

void _boards(DeskServer server, GymWords w) {
  server
    ..answersGet(ApiEndpoints.trainerLeaderboard, [
      {'trainerId': kCoachId, 'normalizedScore': 92, 'sessionCount': 31, 'averageRating': 4.6},
    ])
    ..answersGet(ApiEndpoints.leaderboardByType(const LeaderboardType('attendance')), {
      'type': 'Attendance',
      'period': '2026-12',
      'entries': [
        {'position': 1, 'memberId': kMemberId, 'memberName': w.memberName, 'score': 14, 'scoreLabel': '14 visits'},
      ],
    })
    ..answersGet(ApiEndpoints.trainerDetailedRatings(const TrainerId(kCoachId)), [
      {'id': 'r-1', 'trainerId': kCoachId, 'clientId': kMemberId, 'gymId': kGymId, 'sessionId': 'session-1', 'stars': 4, 'comment': w.text, 'createdAt': '2026-12-01T09:00:00Z'},
    ])
    ..answersGet(ApiEndpoints.testimonialsPending, [
      {'id': 'q-1', 'trainerId': kCoachId, 'gymId': kGymId, 'commentText': w.text, 'createdAt': '2026-12-01T09:00:00Z'},
    ])
    ..answersGet(ApiEndpoints.pendingSuccessStories, <Object>[])
    ..answersGet(ApiEndpoints.challengeAwards, <Object>[]);
}
