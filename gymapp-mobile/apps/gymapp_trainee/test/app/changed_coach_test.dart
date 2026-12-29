import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import 'member_app.dart';

const _recap = '/more/exercise-progress/session/s3';

/// Coach Omar gave every session so far; the desk then sold a package with Coach Dina, who has not
/// met the member yet.
void _nowWithDina(MemberApp app) => app.server.answers[ApiEndpoints.myPackages] = {
      'items': [
        {...runningPackageJson(), 'id': 'pkg-new', 'trainerId': 'trainer-2', 'trainerName': 'Dina', 'assignedAt': '2026-12-20T10:00:00Z'},
        ...finishedPackagesJson(),
      ],
    };

void main() {
  MemberApp.setUpPhone();

  memberTest('what the old coach wrote stays in their name on home, on progress and on the session', (tester, app) async {
    _nowWithDina(app);
    await app.open(tester);
    expect(_heading(tester, const Key('latest_session_feedback')), contains('Omar'));
    expect(find.textContaining('Dina'), findsWidgets, reason: 'the package is with her');

    await app.go(tester, _recap);
    expect(find.textContaining('Omar'), findsWidgets);
    expect(find.textContaining('Dina'), findsNothing, reason: 'she never saw this session');

    app.server.answers[ApiEndpoints.sessionById(const SessionId('x4'))] = sessionDetailJson('x4');
    await app.go(tester, '/schedule/sessions/x4');
    expect(find.textContaining('Omar'), findsWidgets);
    expect(find.textContaining('Dina'), findsNothing);
  });

  memberTest('the days so far are not counted as days with the new coach', (tester, app) async {
    _nowWithDina(app);
    app.server.answers[ApiEndpoints.featureFlagsMe] = flags({for (final key in {...everyFlag, FeatureFlagKeys.ptStrengthWins}) key: true});
    await app.open(tester);
    await app.go(tester, AppRoutes.progress);

    expect(find.textContaining('دلوقتي مع كابتن Dina'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('coach_note_card')), matching: find.textContaining('Omar')), findsOneWidget);
  });
}

/// The line above the words found by [key].
String _heading(WidgetTester tester, Key key) {
  final column = find.ancestor(of: find.byKey(key), matching: find.byType(Column)).first;
  return tester.widget<Text>(find.descendant(of: column, matching: find.byType(Text)).first).data!;
}
