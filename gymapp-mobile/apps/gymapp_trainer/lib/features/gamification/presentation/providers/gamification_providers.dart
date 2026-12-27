import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// What clients think of this coach: the average, the months as best coach and what clients said.
/// It is the coach's public profile: single ratings are for the gym's managers only.
final myRatingsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(activeGymIdProvider);
  final trainerId = ref.watch(authProvider).user?.id;
  if (gymId == null || trainerId == null) return const {};

  return apiClient.get<Map<String, dynamic>>(
    ApiEndpoints.trainerPublicProfile(TrainerId(trainerId)),
    queryParameters: {'gymId': gymId},
    parser: (data) => data is Map<String, dynamic> ? data : {},
  );
});
