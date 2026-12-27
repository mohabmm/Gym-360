import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';

/// One coach on the board: the server's CoachLeaderboardEntryDto, plus the coach's name.
class CoachBoardEntry {
  final String trainerId;

  /// Null when the gym's coach list has no such coach (or did not load).
  final String? name;
  final String? photoUrl;
  final double score;
  final int sessions;

  /// Null until somebody rates the coach this month.
  final double? rating;

  CoachBoardEntry(Map<String, dynamic> json, UserModel? coach)
      : trainerId = json['trainerId'] as String,
        name = coach == null ? null : '${coach.firstName} ${coach.lastName}'.trim(),
        photoUrl = coach?.profilePhotoUrl,
        score = (json['normalizedScore'] as num).toDouble(),
        sessions = (json['sessionCount'] as num).toInt(),
        rating = (json['averageRating'] as num?)?.toDouble();
}

/// The board in the server's order. The server sends ids only, so the names come from the
/// gym's coach list; without that list the board still shows.
final trainerLeaderboardProvider =
    FutureProvider.autoDispose<List<CoachBoardEntry>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(16003) ? (!(gymId.isEmpty)) : mutOn(16004) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
  final coaches = ref.watch(trainersProvider.future).catchError((Object _) => const <UserModel>[]);
  final rows = await apiClient.get<List<Map<String, dynamic>>>(
    ApiEndpoints.trainerLeaderboard,
    queryParameters: {'gymId': gymId},
    parser: (data) => (data as List).cast<Map<String, dynamic>>(),
  );
  final byId = {for (final coach in await coaches) coach.id: coach};
  return [for (final row in rows) CoachBoardEntry(row, byId[row['trainerId']])];
});

final selectedMemberLeaderboardTypeProvider =
    StateProvider<String>((ref) => 'attendance');

final memberLeaderboardProvider =
    FutureProvider.autoDispose<List<LeaderboardEntryModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(16005) ? (!(gymId.isEmpty)) : mutOn(16006) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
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
          .map((e) => trainerRatingFromJson(e as Map<String, dynamic>))
          .toList(),
    );
  },
);

final testimonialsProvider =
    FutureProvider.autoDispose<List<PendingTestimonialModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(16007) ? (!(gymId.isEmpty)) : mutOn(16008) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const [];
  return apiClient.get<List<PendingTestimonialModel>>(
    ApiEndpoints.testimonialsPending,
    queryParameters: {'gymId': gymId},
    parser: (data) => (data as List)
        .map((e) => PendingTestimonialModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});
