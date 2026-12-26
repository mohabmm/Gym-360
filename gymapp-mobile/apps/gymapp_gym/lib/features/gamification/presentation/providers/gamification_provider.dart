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
    'rank': (mutOn(15656) ? (index - 1) : (index + (mutOn(15657) ? (2) : (1)))),
    'trainerName': (mutOn(15658) ? (('Trainer')) : ((json['trainerName'] as String?) ?? 'Trainer')),
    'trainerPhotoUrl': json['trainerPhotoUrl'] as String?,
    'averageRating': (mutOn(15659) ? ((0.0)) : ((json['averageRating'] as num?)?.toDouble() ?? (mutOn(15660) ? (1.0) : (0.0)))),
    'sessionsThisMonth': (mutOn(15661) ? ((0)) : ((mutOn(15662) ? (((json['sessionCount'] as num?)?.toInt())) : ((json['sessionsThisMonth'] as num?)?.toInt() ??
        (json['sessionCount'] as num?)?.toInt())) ?? (mutOn(15663) ? (1) : (0)))),
    'isCoachOfMonth': (mutOn(15664) ? ((false)) : ((mutOn(15665) ? ((json['isCoachOfTheMonth'] as bool?)) : (json['isCoachOfMonth'] as bool? ??
        json['isCoachOfTheMonth'] as bool?)) ?? (mutOn(15666) ? (true) : (false)))),
  };
}

final trainerLeaderboardProvider =
    FutureProvider.autoDispose<List<TrainerLeaderboardEntryModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(15667) ? (!(gymId.isEmpty)) : mutOn(15668) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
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
  if ((mutOn(15669) ? (!(gymId.isEmpty)) : mutOn(15670) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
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
  if ((mutOn(15671) ? (!(gymId.isEmpty)) : mutOn(15672) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
  return apiClient.get<List<PendingTestimonialModel>>(
    ApiEndpoints.testimonialsPending,
    queryParameters: {'gymId': gymId},
    parser: (data) => (data as List)
        .map((e) => PendingTestimonialModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});
