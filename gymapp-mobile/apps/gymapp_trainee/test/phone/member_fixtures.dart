import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/home/presentation/providers/home_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/milestone_memory.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/progress_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../exercise_progress_fixtures.dart';
import '../features/home/journey_fixtures.dart';
import 'session_fixtures.dart';

/// A paying PT member as every screen reads them: five sessions logged as done, three of them
/// with recorded exercises, [package] running, and an older package and a trial behind them.
List<Override> ptMember(SessionPackageModel package) => [
      mySessionsAllProvider.overrideWith((ref) async => fiveLoggedSessions()),
      activePackagesProvider.overrideWith((ref) async => [package]),
      allPackagesProvider.overrideWith((ref) async => [package, finishedPackage, finishedTrial]),
      myExerciseProgressProvider.overrideWith((ref) async => trialBoard(paid: true)),
      myCoachNameProvider.overrideWithValue(package.trainerName),
      finishedTrialProvider.overrideWithValue(null),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
      myTrialRecapProvider.overrideWith((ref) async => null),
      upcomingSessionsProvider.overrideWith((ref) async => const <SessionModel>[]),
      milestoneMemoryProvider.overrideWithValue(null),
      sessionDetailProvider.overrideWith((ref, id) async => throw StateError('not loaded in tests')),
      progressJourneyProvider.overrideWith(
        (ref) async => ProgressJourney.from(const ProgressJourneyModel(userId: 'm1', entries: [])),
      ),
    ];

/// The same member with a coach and a package whose names are as long as they come.
final longNamesPackage =
    lowPackage.copyWith(trainerName: 'عبدالرحمن عبدالعزيز المنصوري Abdelrahman Elmansoury', packageName: 'باقة التدريب الشخصي الذهبية Personal Training Gold');
