import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/session_detail_screen.dart';

import '../exercise_progress_fixtures.dart';
import 'member_fixtures.dart';
import 'phone_harness.dart';

/// A session the coach logged as done without recording its exercises, with a long focus note.
final _plainSession = SessionDetailModel(
  id: 'x4',
  gymId: 'g1',
  trainerId: 't1',
  memberId: 'm1',
  scheduledAt: DateTime(2026, 11, 12, 18, 30),
  durationMinutes: 60,
  sessionType: 'PersonalTraining',
  focus: 'تركيز على عضلات الظهر والكتف مع تمارين إطالة طويلة بعد الحصة والتأكد من وضعية الجسم',
  status: 'Completed',
  createdAt: DateTime(2026, 11, 12),
);

const _noGymPolicy = GymSessionPolicyModel(gymId: '', cancellationWindowHours: 24, noshowThreshold: 3, noshowWindowDays: 30, noshowAction: 'None');

List<Override> _member() => [
      sessionDetailProvider.overrideWith((ref, id) async => _plainSession),
      gymSessionPolicyProvider.overrideWith((ref) async => _noGymPolicy),
      myExerciseProgressProvider.overrideWith((ref) async => trialBoard(paid: true)),
      myCoachNameProvider.overrideWithValue(longNamesPackage.trainerName),
    ];

void main() {
  onEveryPhone('a session without recorded exercises opens as a summary card that fits', (tester, phone) async {
    await PhoneScene(const SessionDetailScreen(sessionId: 'x4'), overrides: _member()).show(tester, phone);

    expect(find.byKey(const Key('session_summary_card')), findsOneWidget);
    await scrollThrough(tester);
    expectFits(tester);
  });

  testWidgets('the session screen says «حصة», the word the rest of the app uses', (tester) async {
    await PhoneScene(const SessionDetailScreen(sessionId: 'x4'), overrides: _member()).show(tester, Phone.iphone);

    expect(find.text('تفاصيل الحصة'), findsOneWidget);
    expect(find.textContaining('جلسة'), findsNothing);
  });
}
