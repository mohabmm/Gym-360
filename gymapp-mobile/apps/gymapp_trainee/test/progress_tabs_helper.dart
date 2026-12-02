import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';

/// The Progress tab's Overview/Strength read the exercise board; Body-focused tests give it an
/// empty one so no request goes out.
final emptyBoardOverride = myExerciseProgressProvider.overrideWith(
  (ref) async => ExerciseProgressModel.fromJson(const <String, dynamic>{}),
);

/// With pt.exercise_progress on the Progress tab opens on Overview; go to Body.
Future<void> openBodyTab(WidgetTester tester) async {
  final tab = find.byKey(const Key('progress_tab_body'));
  if (tab.evaluate().isEmpty) return;
  await tester.tap(tab);
  await tester.pumpAndSettle();
}
