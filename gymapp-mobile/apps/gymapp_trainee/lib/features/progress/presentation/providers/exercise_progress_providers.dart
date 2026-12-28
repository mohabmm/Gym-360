import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../membership/presentation/providers/membership_providers.dart';

/// pt.exercise_progress: every number the coach recorded for the member (gym from the JWT).
final myExerciseProgressProvider = FutureProvider.autoDispose<ExerciseProgressModel>((ref) async {
  return ref.watch(apiClientProvider).get<ExerciseProgressModel>(
        ApiEndpoints.myExerciseProgress,
        parser: (data) => ExerciseProgressModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

/// The member's coach, by name, for the recap's coach card and the share card: the trainer on
/// their packages (newest first as the API returns them), else the membership's assigned trainer.
final myCoachNameProvider = Provider.autoDispose<String?>((ref) {
  String? clean(String? s) => s == null || (mutOn(5727) ? (s.trim().isNotEmpty) : (s.trim().isEmpty)) ? null : s.trim();
  final packages = ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  final fromPackage = packages.map((p) => clean(p.trainerName)).whereType<String>().firstOrNull;
  if (fromPackage != null) return fromPackage;
  final memberships = ref.watch(authProvider).valueOrNull?.user?.gymMemberships ?? const <GymMembershipModel>[];
  return memberships.map((m) => clean(m.assignedTrainerName)).whereType<String>().firstOrNull;
});
