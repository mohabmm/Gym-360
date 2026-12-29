import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/gamification/presentation/providers/gamification_providers.dart';
import 'package:gymapp_trainee/features/gamification/presentation/screens/leaderboard_screen.dart';
import 'package:gymapp_trainee/features/gamification/presentation/screens/rate_trainer_screen.dart';
import 'package:gymapp_trainee/features/gamification/presentation/screens/trainer_public_profile_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';

import '../../helpers/member_screen.dart';
import '../../phone/phone_harness.dart';
import '../../phone/session_fixtures.dart';

void main() {
  group('the coach\'s page', _coachTests);
  group('rating the coach', _ratingTests);
  group('the leaderboard', _leaderboardTests);
}

/// The member as the profile endpoint gives them: coach t1 at this gym, another coach elsewhere.
class _CoachedMember extends SignedInMember {
  @override
  Future<AuthState> build() async => AuthState(
        status: AuthStatus.authenticated,
        user: longNamedMember.copyWith(gymMemberships: const [
          GymMembershipModel(gymId: 'g0', assignedTrainerId: 't0', assignedTrainerName: 'سارة'),
          GymMembershipModel(gymId: 'g1', assignedTrainerId: 't1', assignedTrainerName: 'كابتن عمر'),
        ]),
        currentGymId: 'g1',
      );
}

final _coached = [authProvider.overrideWith(_CoachedMember.new)];

// ── The coach's page ────────────────────────────────────────────────────────────────────────

final _coachPath = ApiEndpoints.trainerPublicProfile(const TrainerId('t1'));

/// TrainerPublicProfileResponse; a coach nobody rated yet has 0 and no comments.
Map<String, dynamic> _coach({double rating = 0, int months = 0, List<String> comments = const []}) => {
      'trainerId': 't1',
      'gymId': 'g1',
      'displayRating': rating,
      'coachOfTheMonthCount': months,
      'testimonials': [
        for (final text in comments)
          {'id': text, 'commentText': text, 'isApproved': true, 'createdAt': '2026-12-01T10:00:00Z'},
      ],
    };

final _whoPath = ApiEndpoints.gymTrainer(const GymId('g1'), const TrainerId('t1'));

/// TrainerDto; what the coach did not write is null.
Map<String, dynamic> _who({String? bio, List<String> specialities = const []}) => {
      'trainerId': 't1',
      'gymId': 'g1',
      'firstName': 'عمر',
      'lastName': 'حسن',
      'profilePhotoUrl': '/api/v1/identity/photos/a/b.jpg',
      'bio': bio,
      'specializations': specialities,
    };

Future<MemberScreen> _openCoach(WidgetTester tester, Map<String, dynamic>? who,
    {Map<String, dynamic>? ratings, List<SessionModel> sessions = const []}) async {
  final app = MemberScreen();
  app.server
    ..onGet(_whoPath, respond: (_) => who == null ? app.server.error(400, message: 'In English.') : app.server.ok(who))
    ..onGet(_coachPath, respond: (_) => app.server.ok(ratings ?? _coach()));
  await app.open(tester, const TrainerPublicProfileScreen(trainerId: 't1'), overrides: [
    ..._coached,
    coachRatingsOnProvider.overrideWithValue(ratings != null),
    mySessionsAllProvider.overrideWith((ref) async => sessions),
  ]);
  return app;
}

void _coachTests() {
  testWidgets('shows who the coach is: photo, words, specialities and the sessions you had together', (tester) async {
    await _openCoach(tester, _who(bio: '10 سنين مع المبتدئين', specialities: ['نزول وزن', 'تأهيل']), sessions: [
      loggedSession('s1', DateTime(2026, 12, 1, 18)),
      loggedSession('s2', DateTime(2026, 12, 3, 18)),
      loggedSession('s3', DateTime(2026, 12, 5, 18)).copyWith(trainerId: 'other'),
    ]);

    for (final text in ['كابتن عمر حسن', '10 سنين مع المبتدئين', 'نزول وزن', 'تأهيل', 'حصصكم سوا لحد دلوقتي: حصتين']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(tester.widget<AvatarWidget>(find.byType(AvatarWidget)).imageUrl, '/api/v1/identity/photos/a/b.jpg');
  });

  testWidgets('says nothing of ratings while the gym keeps them off', (tester) async {
    final app = await _openCoach(tester, _who());

    expect(find.text('التقييم'), findsNothing);
    expect(find.text('—'), findsNothing);
    expect(app.server.recorded.where((r) => r.path == _coachPath), isEmpty);
  });

  testWidgets('with ratings on shows the stars, the months as coach of the month and what clients wrote', (tester) async {
    await _openCoach(tester, _who(), ratings: _coach(rating: 4.7, months: 2, comments: ['بيتابعني كل يوم']));

    for (final text in ['4.7', '2', 'بيتابعني كل يوم']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('a coach nobody rated yet has no rating, not one of zero', (tester) async {
    await _openCoach(tester, _who(), ratings: _coach());

    expect(find.text('التقييم'), findsNothing);
  });

  testWidgets('a page that cannot be loaded says so in Arabic', (tester) async {
    await _openCoach(tester, null);

    expect(find.text(failedAr), findsOneWidget);
  });
}

// ── Rating the coach ────────────────────────────────────────────────────────────────────────

/// Rates session s1, which coach [coachId] gave, with four stars and a comment.
Future<MemberScreen> _rate(WidgetTester tester, {required String coachId, bool refuses = false}) async {
  final app = MemberScreen();
  app.server
    ..onGet(ApiEndpoints.sessionById(const SessionId('s1')),
        respond: (_) => app.server.ok({
              'id': 's1',
              'gymId': 'g1',
              'trainerId': coachId,
              'memberId': 'm1',
              'scheduledAt': '2026-12-20T16:30:00Z',
              'durationMinutes': 60,
              'sessionType': 'PersonalTraining',
              'status': 'Completed',
              'createdAt': '2026-12-18T10:00:00Z',
            }))
    ..onPost(ApiEndpoints.trainerRatings, respond: (_) => refuses ? app.server.error(500) : app.server.created('r1'));
  await app.open(tester, const RateTrainerScreen(sessionId: 's1'), overrides: _coached);
  await tester.tap(find.byIcon(Icons.star).at(3));
  await fillFields(tester, {'تعليق (اختياري)': 'شرحه واضح'});
  await tapAndSettle(tester, find.text('إرسال التقييم'));
  return app;
}

void _ratingTests() {
  // 't2' gave the session before the member moved to coach t1.
  for (final coachId in ['t1', 't2']) {
    testWidgets('goes to $coachId, the coach who gave that session, then closes', (tester) async {
      final app = await _rate(tester, coachId: coachId);

      final body = app.sent('POST', ApiEndpoints.trainerRatings).single as Map<String, dynamic>;
      expect((body['gymId'], body['trainerId'], body['sessionId']), ('g1', coachId, 's1'));
      expect((body['stars'], body['comment']), (4, 'شرحه واضح'));
      expect(MemberScreen.closed, findsOneWidget);
    });
  }

  testWidgets('a rating that was not saved says so and stays open', (tester) async {
    await _rate(tester, coachId: 't1', refuses: true);

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('شرحه واضح'), findsOneWidget);
  });
}

// ── The leaderboard ─────────────────────────────────────────────────────────────────────────

/// LeaderboardEntryDto; the server writes [label] in English.
Map<String, dynamic> _entry(int position, String name, num score, String label) => {
      'position': position,
      'memberId': name,
      'memberName': name,
      'memberPhotoUrl': null,
      'score': score,
      'scoreLabel': label,
    };

Map<String, dynamic> _board(String type, Map<String, dynamic> first, {Map<String, dynamic>? mine}) => {
      'type': type,
      'period': '2026-12',
      'entries': [first],
      'myPosition': mine,
      'totalParticipants': 1,
      'optedOutCount': 0,
    };

String _boardPath(String type) => ApiEndpoints.leaderboardByType(LeaderboardType(type));

void _leaderboardTests() {
  testWidgets('each list says in Arabic what its number is, for the first and for the member', (tester) async {
    final app = MemberScreen();
    app.server
      ..onGet(_boardPath('attendance'),
          respond: (_) => app.server.ok(_board('Attendance', _entry(1, 'أحمد', 12, '12 sessions'), mine: _entry(5, 'منى', 3, '3 sessions'))))
      ..onGet(_boardPath('weightloss'),
          respond: (_) => app.server.ok(_board('WeightLoss', _entry(1, 'أحمد', 3.2, '3.2% lost'), mine: _entry(5, 'منى', 1.4, '1.4% lost'))))
      ..onGet(_boardPath('consistency'), respond: (_) => app.server.ok(_board('Consistency', _entry(1, 'أحمد', 90, '90%'))));
    await app.open(tester, const LeaderboardScreen());

    for (final (tab, scores) in const [
      ('الحضور', ['12 حصة', '3 حصص', '#5']),
      ('فقدان الوزن', ['نزل 3.2%', 'نزل 1.4%', '#5']),
      ('الالتزام', ['90%']),
    ]) {
      await tapAndSettle(tester, find.text(tab));
      for (final score in scores) {
        expect(find.text(score), findsOneWidget, reason: '$tab: $score');
      }
    }
  });

  testWidgets('a list that cannot be loaded says so in Arabic instead of "no data"', (tester) async {
    final app = MemberScreen();
    app.server.onGet(_boardPath('attendance'), respond: (_) => app.server.error(400, message: 'In English.'));
    await app.open(tester, const LeaderboardScreen());

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('لا توجد بيانات بعد'), findsNothing);
  });
}
