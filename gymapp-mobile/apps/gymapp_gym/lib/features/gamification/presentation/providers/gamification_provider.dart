import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

// BE CoachLeaderboardEntryDto fields: trainerId, normalizedScore, totalRatings,
// uniqueClients, sessionCount, isCoachOfTheMonth. Flutter model expects additional
// fields (rank, trainerName, averageRating, sessionsThisMonth). Normalize here.
Map<String, dynamic> _normalizeTrainerLeaderboardEntry(
    Map<String, dynamic> json, int index) {
  return {
    ...json,
    'rank': (mutOn(15737) ? (index - 1) : (index + (mutOn(15738) ? (2) : (1)))),
    'trainerName': (mutOn(15739) ? (('Trainer')) : ((json['trainerName'] as String?) ?? 'Trainer')),
    'trainerPhotoUrl': json['trainerPhotoUrl'] as String?,
    'averageRating': (mutOn(15740) ? ((0.0)) : ((json['averageRating'] as num?)?.toDouble() ?? (mutOn(15741) ? (1.0) : (0.0)))),
    'sessionsThisMonth': (mutOn(15742) ? ((0)) : ((mutOn(15743) ? (((json['sessionCount'] as num?)?.toInt())) : ((json['sessionsThisMonth'] as num?)?.toInt() ??
        (json['sessionCount'] as num?)?.toInt())) ?? (mutOn(15744) ? (1) : (0)))),
    'isCoachOfMonth': (mutOn(15745) ? ((false)) : ((mutOn(15746) ? ((json['isCoachOfTheMonth'] as bool?)) : (json['isCoachOfMonth'] as bool? ??
        json['isCoachOfTheMonth'] as bool?)) ?? (mutOn(15747) ? (true) : (false)))),
  };
}

final trainerLeaderboardProvider =
    FutureProvider.autoDispose<List<TrainerLeaderboardEntryModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(15748) ? (!(gymId.isEmpty)) : mutOn(15749) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
  return apiClient.get<List<TrainerLeaderboardEntryModel>>(
    ApiEndpoints.trainerLeaderboard,
    queryParameters: {'gymId': gymId},
    parser: (data) {
      final list = data as List;
      return list.asMap().entries
          .map((e) => TrainerLeaderboardEntryModel.fromJson(
              _normalizeTrainerLeaderboardEntry(
                  e.value as Map<String, dynamic>, e.key)))
          .toList();
    },
  );
});

final selectedMemberLeaderboardTypeProvider =
    StateProvider<String>((ref) => 'attendance');

final memberLeaderboardProvider =
    FutureProvider.autoDispose<List<LeaderboardEntryModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(15750) ? (!(gymId.isEmpty)) : mutOn(15751) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
  final type = ref.watch(selectedMemberLeaderboardTypeProvider);
  final leaderboard = await apiClient.get<LeaderboardModel>(
    ApiEndpoints.leaderboardByType(LeaderboardType(type)),
    queryParameters: {'gymId': gymId},
    parser: (data) => LeaderboardModel.fromJson(data as Map<String, dynamic>),
  );
  return leaderboard.entries;
});

final trainerRatingsDetailProvider =
    FutureProvider.autoDispose.family<List<TrainerRatingModel>, String>(
  (ref, trainerId) async {
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<List<TrainerRatingModel>>(
      ApiEndpoints.trainerDetailedRatings(TrainerId(trainerId)),
      parser: (data) => (data as List)
          .map((e) => TrainerRatingModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  },
);

final testimonialsProvider =
    FutureProvider.autoDispose<List<PendingTestimonialModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(15752) ? (!(gymId.isEmpty)) : mutOn(15753) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
  return apiClient.get<List<PendingTestimonialModel>>(
    ApiEndpoints.testimonialsPending,
    queryParameters: {'gymId': gymId},
    parser: (data) => (data as List)
        .map((e) => PendingTestimonialModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});
