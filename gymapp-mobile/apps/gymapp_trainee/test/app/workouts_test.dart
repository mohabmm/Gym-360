import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../integration/helpers/sample_payloads.dart';
import 'languages.dart';
import 'member_app.dart';

/// The workouts tab only shows: what the coach set, what they logged, and how exercises look.
void main() {
  MemberApp.setUpPhone();
  group('the workouts tab', _tabTests);
  group('looking for an exercise', _searchTests);
  group('a workout from the coach', _previewTests);
}

void _tabTests() {
  memberTestInBothLanguages('calls what the coach logged a session with the coach, never a workout of their own', (tester, app, isArabic) async {
    for (final path in [AppRoutes.workouts, AppRoutes.workoutHistory]) {
      await app.go(tester, path);
      expect(find.text(isArabic ? 'حصة مع مدربك' : 'Session with your coach'), findsOneWidget, reason: path);
      expect(find.text(isArabic ? '08/11/2026' : 'Nov 08, 2026'), findsOneWidget, reason: path);
    }
  });

  memberTest('shows the last five sessions, and the rest from "view all"', (tester, app) async {
    app.server.answers
      ..[ApiEndpoints.workoutLogs] = {
        'items': [for (var i = 1; i <= 6; i++) {...workoutLogJson(id: 'log-$i', sets: i), 'durationMinutes': null}],
      }
      ..[ApiEndpoints.featureFlagsMe] = flags({for (final key in everyFlag) key: key != FeatureFlagKeys.ptExerciseProgress});
    await app.open(tester);
    await app.go(tester, AppRoutes.workouts);
    expect(find.text('حصة مع مدربك'), findsNWidgets(5));

    await app.tap(tester, find.text('عرض الكل'));

    expect(app.at, AppRoutes.workoutHistory);
    expect(find.text('حصة مع مدربك'), findsNWidgets(6));
  });

  memberTest('with nothing more to show has no "view all"; the clock leads to the member\'s training', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.workouts);
    expect(find.text('عرض الكل'), findsNothing);

    await app.tap(tester, find.byIcon(Icons.history));

    expect(app.at, AppRoutes.exerciseProgress);
  });

  // It left the place empty: a member with a workout from the coach read that there was none.
  memberTest('what the coach set, when it could not be read, says so and can be asked for again', (tester, app) async {
    app.server.refuse(ApiEndpoints.workoutAssignments, 500);
    await app.open(tester);
    await app.go(tester, AppRoutes.workouts);

    app.server.recover(ApiEndpoints.workoutAssignments);
    await app.tap(tester, find.text('إعادة المحاولة'));

    expect(find.text('تمارين مخصصة لك'), findsOneWidget);
  });
}

void _searchTests() {
  Map<String, dynamic> exercise(String id, String name, {String? nameAr, List<String> muscles = const []}) =>
      {...Samples.exercise(), 'id': id, 'name': name, 'nameAr': nameAr, 'muscleGroups': muscles};
  final search = find.byType(TextField);

  memberTest('asks the server for the words typed and shows what it found, by its Arabic name', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.workouts);
    app.server.answers[ApiEndpoints.exercises] = [exercise('e1', 'Squat', nameAr: 'سكوات', muscles: ['Quadriceps']), exercise('e2', 'Plank')];

    await tester.enterText(search, 'سكو');
    await MemberApp.settle(tester);

    expect(app.server.http.recorded.last.q('search'), 'سكو');
    expect(find.text('نتائج البحث'), findsOneWidget);
    expect(find.text('سكوات'), findsOneWidget);
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'Plank')).subtitle, isNull);
    await app.tap(tester, find.text('سكوات'));
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  memberTest('says so when nothing was found', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.workouts);
    app.server.answers[ApiEndpoints.exercises] = <dynamic>[];

    await tester.enterText(search, 'xx');
    await MemberApp.settle(tester);

    expect(find.text('لا توجد نتائج'), findsOneWidget);
  });

  // The box came back empty while the tab still showed only what was searched for before.
  memberTest('leaving the tab and coming back starts afresh', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.workouts);
    await tester.enterText(search, 'سكو');
    await MemberApp.settle(tester);

    await app.go(tester, AppRoutes.home);
    await app.go(tester, AppRoutes.workouts);

    expect(tester.widget<TextField>(search).controller?.text ?? '', isEmpty);
    expect(find.text('نتائج البحث'), findsNothing);
    expect(find.text('مكتبة التمارين'), findsOneWidget);
  });
}

void _previewTests() {
  memberTest('lists its exercises in order, each with all the coach wrote', (tester, app) async {
    app.server.answers[ApiEndpoints.workoutById(const WorkoutId('workout-1'))] = {
      ...Samples.workout(),
      'exercises': [
        {'id': 'b', 'exerciseId': 'e2', 'orderIndex': 1, 'sets': 2, 'durationSeconds': 45, 'notes': 'ظهرك مفرود', 'exercise': {...Samples.exercise(), 'nameAr': 'بلانك'}},
        {'id': 'a', 'exerciseId': 'e1', 'orderIndex': 0, 'sets': 4, 'reps': '10', 'weight': 62.5, 'restSeconds': 90},
      ],
    };
    await app.open(tester);
    await app.go(tester, AppRoutes.workouts);
    await app.tap(tester, find.text('عرض'));

    final rows = tester.widgetList<ListTile>(find.byType(ListTile)).map((t) => ((t.title! as Text).data, (t.subtitle! as Text).data)).toList();
    expect(rows, [
      ('تمرين 1', '4 مجموعات • 10 عدّة • 62.5 كجم • راحة 90 ثانية'),
      ('بلانك', 'مجموعتين • 45 ثانية\nظهرك مفرود'),
    ]);
    expect(find.text('التمرين ده بتعمله مع مدربك، وهو اللي بيسجّله.'), findsOneWidget);
  });
}
