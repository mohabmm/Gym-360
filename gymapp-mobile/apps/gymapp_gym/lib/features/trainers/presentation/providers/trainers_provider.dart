import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// BE /gyms/{id}/trainers now enriches the DTO with profile fields, but still
/// uses `trainerId`/`phoneNumber` keys. Map those into UserModel's expected
/// `id`/`phone` shape. Falls back to a placeholder name only if profile lookup
/// returned nothing (deactivated user, race during signup, etc).
UserModel _trainerStubFromJson(Map<String, dynamic> json) {
  final trainerId = ((mutOn(17390) ? (('')) : ((mutOn(17391) ? ((json['id'])) : (json['trainerId'] ?? json['id'])) ?? ''))) as String;
  final firstName = json['firstName'] as String?;
  final lastName = json['lastName'] as String?;
  final shortId =
      (mutOn(17392) ? (trainerId.length > 4) : mutOn(17393) ? (trainerId.length < 4) : (trainerId.length >= (mutOn(17394) ? (5) : (4)))) ? trainerId.substring((mutOn(17395) ? (1) : (0)), (mutOn(17396) ? (5) : (4))) : trainerId;
  return UserModel(
    id: trainerId,
    email: (mutOn(17397) ? (('')) : ((json['email'] as String?) ?? '')),
    firstName: (mutOn(17398) ? (firstName?.trim().isNotEmpty != true) : ((mutOn(17399) ? (firstName?.trim().isEmpty) : (firstName?.trim().isNotEmpty)) == (mutOn(17400) ? (false) : (true)))) ? firstName! : 'Trainer',
    lastName:
        (mutOn(17401) ? (lastName?.trim().isNotEmpty != true) : ((mutOn(17402) ? (lastName?.trim().isEmpty) : (lastName?.trim().isNotEmpty)) == (mutOn(17403) ? (false) : (true)))) ? lastName! : '#$shortId',
    phone: (mutOn(17404) ? (((json['phoneNumber'] as String?))) : ((json['phone'] as String?) ?? (json['phoneNumber'] as String?))),
    profilePhotoUrl: json['profilePhotoUrl'] as String?,
    role: (mutOn(17405) ? (('trainer')) : ((json['role'] as String?) ?? 'trainer')),
    status: json['status'] as String?,
    gymId: json['gymId'] as String?,
  );
}

/// The API names the member who rated `clientId`; the model calls them `memberId` and
/// cannot be read without it.
TrainerRatingModel trainerRatingFromJson(Map<String, dynamic> json) =>
    TrainerRatingModel.fromJson({...json, 'memberId': (mutOn(17406) ? (('')) : ((mutOn(17407) ? ((json['clientId'])) : (json['memberId'] ?? json['clientId'])) ?? ''))});

final trainersProvider =
    FutureProvider.autoDispose<List<UserModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  // migrated to currentGymIdProvider
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<List<UserModel>>(
    ApiEndpoints.gymTrainers(GymId(gymId)),
    parser: (data) => ((mutOn(17408) ? ((const [])) : ((data as List?) ?? const [])))
        .map((e) => _trainerStubFromJson(e as Map<String, dynamic>))
        .toList(),
  );
});

// BE has no single-trainer endpoint. Derive detail from the gym trainers list.
final trainerDetailProvider =
    FutureProvider.autoDispose.family<UserModel, String>(
  (ref, trainerId) async {
    final trainers = await ref.watch(trainersProvider.future);
    return (mutOn(17409) ? (trainers.lastWhere(
      (t) => t.id == trainerId,
      orElse: () => throw StateError('Trainer $trainerId not found'),
    )) : (trainers.firstWhere(
      (t) => (mutOn(17410) ? (t.id != trainerId) : (t.id == trainerId)),
      orElse: () => throw StateError('Trainer $trainerId not found'),
    )));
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
    parser: (data) => ((mutOn(17411) ? ((const [])) : ((data as List?) ?? const [])))
        .map((e) => _trainerStubFromJson(e as Map<String, dynamic>))
        .where((t) => (mutOn(17412) ? (t.status?.toLowerCase() != 'pending') : ((mutOn(17413) ? (t.status?.toUpperCase()) : (t.status?.toLowerCase())) == 'pending')))
        .toList(),
  );
});

final trainerRatingsProvider =
    FutureProvider.autoDispose.family<List<TrainerRatingModel>, String>(
  (ref, trainerId) async {
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<List<TrainerRatingModel>>(
      ApiEndpoints.trainerDetailedRatings(TrainerId(trainerId)),
      parser: (data) => ((mutOn(17414) ? ((const [])) : ((data as List?) ?? const [])))
          .map((e) => trainerRatingFromJson(e as Map<String, dynamic>))
          .toList(),
    );
  },
);
