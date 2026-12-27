import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/session_progress_screen.dart';

import '../../exercise_progress_fixtures.dart';
import '../../features/home/journey_fixtures.dart';
import '../../phone/member_fixtures.dart';
import '../../phone/phone_harness.dart';

/// The board as the phone had it before the coach logged session 3.
ExerciseProgressModel _boardBeforeSession3() {
  final json = trialBoardJson(paid: true);
  json['sessions'] = (json['sessions'] as List).where((s) => (s as Map)['sessionId'] != 's3').toList();
  return ExerciseProgressModel.fromJson(json);
}

/// The recap of session 3, with [load] answering each request for the board.
Future<void> _open(WidgetTester tester, Future<ExerciseProgressModel> Function() load) => PhoneScene(
      const SessionProgressScreen(sessionId: 's3'),
      overrides: [
        ...ptMember(runningPackage),
        authProvider.overrideWith(SignedInMember.new),
        myExerciseProgressProvider.overrideWith((ref) => load()),
      ],
    ).show(tester, Phone.iphone);

void main() {
  testWidgets('a recap opened while the board reloads waits for it instead of saying "nothing here"', (tester) async {
    final fresh = Completer<ExerciseProgressModel>();
    var loads = 0;
    await _open(tester, () async => loads++ == 0 ? _boardBeforeSession3() : await fresh.future);
    expect(find.byIcon(Icons.event_busy), findsOneWidget, reason: 'the old board has no session 3');

    // The push about session 3 is tapped: the board is asked for again.
    ProviderScope.containerOf(tester.element(find.byType(SessionProgressScreen))).invalidate(myExerciseProgressProvider);
    await tester.pump();
    await tester.pump();
    expect(find.byIcon(Icons.event_busy), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    fresh.complete(trialBoard(paid: true));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.event_busy), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const Key('recap_share_appbar')), findsOneWidget);
  });

  testWidgets('a recap that is not there yet can be pulled to ask again, and shows once the coach logged it', (tester) async {
    var logged = false;
    await _open(tester, () async => logged ? trialBoard(paid: true) : _boardBeforeSession3());
    expect(find.byIcon(Icons.event_busy), findsOneWidget);

    logged = true;
    await tester.drag(find.byIcon(Icons.event_busy), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.event_busy), findsNothing);
    expect(find.byKey(const Key('recap_share_appbar')), findsOneWidget);
  });
}
