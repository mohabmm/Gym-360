import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/gamification/presentation/screens/coach_leaderboard_screen.dart';
import 'package:gymapp_gym/features/gamification/presentation/screens/member_leaderboard_screen.dart';
import 'package:gymapp_gym/features/gamification/presentation/screens/moderate_testimonials_screen.dart';
import 'package:gymapp_gym/features/gamification/presentation/screens/trainer_ratings_detail_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../../helpers/desk_server.dart';
import '../../helpers/phone.dart';
import '../../integration/helpers/test_api_client.dart';

const _coaches = ApiEndpoints.trainerLeaderboard;
final _trainers = ApiEndpoints.gymTrainers(kGym);
final _members = ApiEndpoints.leaderboardByType(const LeaderboardType('attendance'));
final _ratings = ApiEndpoints.trainerDetailedRatings(const TrainerId('t-1'));
const _pending = ApiEndpoints.testimonialsPending;
final _moderate = ApiEndpoints.trainerTestimonials(const TrainerId('t-1'));

void main() {
  _coachBoardTests();
  _memberBoardTests();
  _ratingTests();
  _testimonialTests();
}

/// CoachLeaderboardEntryDto: an id and numbers, no name; no rating is null.
Map<String, dynamic> _coach(String id, {required int score, double? rating}) => {
      'trainerId': id,
      'normalizedScore': score,
      'totalRatings': rating == null ? 0 : 5,
      'uniqueClients': 4,
      'sessionCount': 31,
      'isCoachOfTheMonth': false,
      'averageRating': rating,
    };

void _coachBoardTests() {
  DeskServer board() => DeskServer()..answersGet(_coaches, [_coach('t-1', score: 92, rating: 4.6), _coach('t-2', score: 40)]);

  testWidgets('each coach is on the board by name, and one nobody rated has no rating, not 0', (tester) async {
    final server = board()
      ..answersGet(_trainers, [
        {'trainerId': 't-2', 'firstName': 'سارة', 'lastName': 'محمد'},
        {'trainerId': 't-1', 'firstName': 'عمر', 'lastName': 'سعيد'},
      ]);
    await server.open(tester, const CoachLeaderboardScreen(), role: 'owner');

    for (final text in ['عمر سعيد', 'سارة محمد', '92', '4.6', '—']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('0.0'), findsNothing);
    expect(find.text('31 حصة'), findsNWidgets(2));
    expect(tester.getTopLeft(find.text('عمر سعيد')).dy, lessThan(tester.getTopLeft(find.text('سارة محمد')).dy));
  });

  testWidgets('the board still shows when the coach names do not load', (tester) async {
    await (board()..refusesGet(_trainers, 500, 'SERVER_ERROR')).open(tester, const CoachLeaderboardScreen(), role: 'owner');

    expect(find.text('92'), findsOneWidget);
    expect(find.text('مدرب'), findsNWidgets(2));
  });
}

void _memberBoardTests() {
  testWidgets('members are ranked with their sessions, in Arabic', (tester) async {
    final server = DeskServer()
      ..answersGet(_members, {
        'type': 'Attendance',
        'period': '2026-12',
        'entries': [
          {'position': 1, 'memberId': 'm-1', 'memberName': 'منى علي', 'memberPhotoUrl': null, 'score': 14, 'scoreLabel': '14 sessions'},
          {'position': 2, 'memberId': 'm-2', 'memberName': '', 'memberPhotoUrl': null, 'score': 9.0, 'scoreLabel': '9 sessions'},
        ],
        'myPosition': null,
        'totalParticipants': 2,
        'optedOutCount': 0,
      });
    await server.open(tester, const MemberLeaderboardScreen(), role: 'owner');

    for (final text in ['1', 'منى علي', '14 حصة', '2', '9 حصة']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });
}

/// TrainerRatingDto: the member is `clientId`, not `memberId`.
Map<String, dynamic> _rating(int stars, String? comment) => {
      'id': 'r-$stars',
      'trainerId': 't-1',
      'clientId': 'm-1',
      'sessionId': 's-$stars',
      'stars': stars,
      'comment': comment,
      'createdAt': '2026-12-20T10:00:00Z',
    };

void _ratingTests() {
  DeskServer rated() => DeskServer()..answersGet(_ratings, [_rating(5, 'كابتن شاطر'), _rating(4, null)]);

  testWidgets("a coach's ratings show the average, the count, the day and the words", (tester) async {
    await rated().open(tester, const TrainerRatingsDetailScreen(trainerId: 't-1'), role: 'owner');

    for (final text in ['4.5', '2', 'كابتن شاطر']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('20/12/2026'), findsNWidgets(2));
  });

  test("the coach's own page reads the same ratings", () async {
    final ratings = await rated().container().read(trainerRatingsProvider('t-1').future);

    expect(ratings.map((r) => (r.stars, r.memberId)), [(5, 'm-1'), (4, 'm-1')]);
  });
}

class _SignedInOwner extends DeskAuth {
  @override
  Future<AuthState> build() async => const AuthState(
        status: AuthStatus.authenticated,
        currentGymId: kGymId,
        staffRole: 'owner',
        user: UserModel(id: kDeskId, email: 'owner@gym.eg', firstName: 'Owner', lastName: 'Gym', role: 'owner'),
      );
}

/// The screen as the app shows it: with the signed-in person already known.
class _Signed extends ConsumerWidget {
  const _Signed();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(authProvider).hasValue ? const ModerateTestimonialsScreen() : const SizedBox();
}

DeskServer _testimonials() => DeskServer()
  ..more.add(authProvider.overrideWith(_SignedInOwner.new))
  ..answersGet(_pending, [
    {'id': 'c-1', 'trainerId': 't-1', 'gymId': kGymId, 'commentText': 'أحسن مدرب اتمرنت معاه', 'createdAt': '2026-12-20T10:00:00Z'},
  ]);

void _testimonialTests() {
  for (final (button, approved) in [('موافقة', true), ('رفض', false)]) {
    testWidgets('"$button" sends that decision on that testimonial', (tester) async {
      final server = _testimonials()..accepts(_moderate);
      await server.open(tester, const _Signed());
      expect(find.text('أحسن مدرب اتمرنت معاه'), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();

      expect(server.writes, ['POST $_moderate']);
      expect(server.lastSent, {'testimonialId': 'c-1', 'gymId': kGymId, 'isApproved': approved, 'moderatedBy': kDeskId});
      expect(server.reads, [_pending, _pending], reason: 'the list is read again');
    });
  }

  testWidgets('a refused decision leaves the testimonial waiting and says why', (tester) async {
    await (_testimonials()..refusesPost(_moderate, 403, 'FORBIDDEN')).open(tester, const _Signed());
    await tester.tap(find.text('موافقة'));
    await tester.pumpAndSettle();

    expect(find.text('ليس لديك صلاحية لتنفيذ هذا الإجراء.'), findsOneWidget);
    expect(find.text('أحسن مدرب اتمرنت معاه'), findsOneWidget);
  });

  testWidgets('a gym whose plan has no testimonials is told so, not to try again', (tester) async {
    final server = DeskServer()..refusesGet(_pending, 403, 'PLAN.FEATURE_NOT_AVAILABLE');
    await server.open(tester, const _Signed());

    expect(find.text('مراجعة آراء العملاء متاحة في باقة Pro فقط.'), findsOneWidget);
    expect(find.text('خطأ في التحميل'), findsNothing);
  });
}
