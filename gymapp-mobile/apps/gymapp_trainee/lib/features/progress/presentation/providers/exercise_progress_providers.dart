import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../../home/domain/journey_snapshot.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';

/// pt.exercise_progress: every number the coach recorded for the member (gym from the JWT).
final myExerciseProgressProvider = FutureProvider.autoDispose<ExerciseProgressModel>((ref) async {
  ref.keepForMember();
  return ref.watch(apiClientProvider).get<ExerciseProgressModel>(
        ApiEndpoints.myExerciseProgress,
        parser: (data) => ExerciseProgressModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

/// The member's coach, by name, for the recap's coach card and the share card: the trainer on
/// their running package, else the last one they trained on (a finished trial is when their name
/// sells the next package), else the membership's assigned trainer.
final myCoachNameProvider = Provider.autoDispose<String?>((ref) {
  String? clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
  final packages = ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  final fromPackage = packages.map((p) => clean(p.trainerName)).whereType<String>().firstOrNull;
  if (fromPackage != null) return fromPackage;
  final last = PackageBalance.of(ref.watch(allPackagesProvider).valueOrNull ?? const []).coachName;
  if (last != null) return last;
  final memberships = ref.watch(authProvider).valueOrNull?.user?.gymMemberships ?? const <GymMembershipModel>[];
  return memberships.map((m) => clean(m.assignedTrainerName)).whereType<String>().firstOrNull;
});

/// One of the member's coaches by id. Null when it is none of those the member's packages name; a
/// member with no packages has only the coach of their membership.
final coachByIdProvider = Provider.autoDispose.family<String?, String>((ref, trainerId) {
  final names = ref.watch(coachNamesProvider);
  return names.isEmpty ? ref.watch(myCoachNameProvider) : names[trainerId];
});

/// The coach who gave one of the member's sessions, by name: a note and a recap are theirs, also
/// after the member moved to another coach. Null when nobody can say who it was.
final coachOfSessionProvider = Provider.autoDispose.family<String?, String>((ref, sessionId) {
  final session = (ref.watch(mySessionsAllProvider).valueOrNull ?? const <SessionModel>[])
      .where((s) => s.id == sessionId)
      .firstOrNull;
  if (session != null) return ref.watch(coachByIdProvider(session.trainerId));
  // Not on the list (yet): with one coach ever, it was that one.
  return ref.watch(coachNamesProvider).length > 1 ? null : ref.watch(myCoachNameProvider);
});
