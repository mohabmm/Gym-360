import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// BE /gyms/{id}/trainers now enriches the DTO with profile fields, but still
/// uses `trainerId`/`phoneNumber` keys. Map those into UserModel's expected
/// `id`/`phone` shape. Falls back to a placeholder name only if profile lookup
/// returned nothing (deactivated user, race during signup, etc).
UserModel _trainerStubFromJson(Map<String, dynamic> json) {
  final trainerId = (json['trainerId'] ?? json['id'] ?? '') as String;
  final firstName = json['firstName'] as String?;
  final lastName = json['lastName'] as String?;
  final shortId =
      trainerId.length >= 4 ? trainerId.substring(0, 4) : trainerId;
  return UserModel(
    id: trainerId,
    email: (json['email'] as String?) ?? '',
    firstName: firstName?.trim().isNotEmpty == true ? firstName! : 'Trainer',
    lastName:
        lastName?.trim().isNotEmpty == true ? lastName! : '#$shortId',
    phone: (json['phone'] as String?) ?? (json['phoneNumber'] as String?),
    profilePhotoUrl: json['profilePhotoUrl'] as String?,
    role: (json['role'] as String?) ?? 'trainer',
    status: json['status'] as String?,
    gymId: json['gymId'] as String?,
  );
}

/// The API names the member who rated `clientId`; the model calls them `memberId` and
/// cannot be read without it.
TrainerRatingModel trainerRatingFromJson(Map<String, dynamic> json) =>
    TrainerRatingModel.fromJson({...json, 'memberId': json['memberId'] ?? json['clientId'] ?? ''});

final trainersProvider =
    FutureProvider.autoDispose<List<UserModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  // migrated to currentGymIdProvider
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<List<UserModel>>(
    ApiEndpoints.gymTrainers(GymId(gymId)),
    parser: (data) => ((data as List?) ?? const [])
        .map((e) => _trainerStubFromJson(e as Map<String, dynamic>))
        .toList(),
  );
});

// BE has no single-trainer endpoint. Derive detail from the gym trainers list.
final trainerDetailProvider =
    FutureProvider.autoDispose.family<UserModel, String>(
  (ref, trainerId) async {
    final trainers = await ref.watch(trainersProvider.future);
    return trainers.firstWhere(
      (t) => t.id == trainerId,
      orElse: () => throw StateError('Trainer $trainerId not found'),
    );
  },
);

final pendingTrainersProvider =
    FutureProvider.autoDispose<List<UserModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  // migrated to currentGymIdProvider
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<List<UserModel>>(
    ApiEndpoints.gymTrainers(GymId(gymId)),
    queryParameters: const {'status': 'pending'},
    parser: (data) => ((data as List?) ?? const [])
        .map((e) => _trainerStubFromJson(e as Map<String, dynamic>))
        .where((t) => t.status?.toLowerCase() == 'pending')
        .toList(),
  );
});

/// Coaches who left while clients of theirs still have sessions, waiting for another coach.
final coachesWhoLeftProvider = FutureProvider.autoDispose<List<UserModel>>((ref) {
  return ref.watch(apiClientProvider).get<List<UserModel>>(
        ApiEndpoints.gymTrainers(GymId(ref.watch(currentGymIdProvider))),
        queryParameters: const {'status': 'left'},
        parser: (data) => [
          for (final e in (data as List?) ?? const [])
            // A server from before this answers "nobody"; its own list is of other coaches.
            if ((e as Map<String, dynamic>)['status'] == 'Rejected') _trainerStubFromJson(e),
        ],
      );
});

final trainerRatingsProvider =
    FutureProvider.autoDispose.family<List<TrainerRatingModel>, String>(
  (ref, trainerId) async {
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<List<TrainerRatingModel>>(
      ApiEndpoints.trainerDetailedRatings(TrainerId(trainerId)),
      parser: (data) => ((data as List?) ?? const [])
          .map((e) => trainerRatingFromJson(e as Map<String, dynamic>))
          .toList(),
    );
  },
);
