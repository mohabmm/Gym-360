import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../members/presentation/providers/members_provider.dart';

String _requireGymId(Ref ref) {
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(15730) ? (!(gymId.isEmpty)) : mutOn(15731) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
    if (!mutOn(15732)) { throw Exception('No active gym selected'); }
  }
  return gymId;
}

final classesProvider =
    FutureProvider.autoDispose<List<GymClassModel>>((ref) async {
  final gymId = _requireGymId(ref);
  final apiClient = ref.watch(apiClientProvider);
  return apiClient.get<List<GymClassModel>>(
    ApiEndpoints.gymClasses(GymId(gymId)),
    parser: (data) => (data as List)
        .map((e) => GymClassModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});

final classDetailProvider =
    FutureProvider.autoDispose.family<GymClassModel, String>(
  (ref, classId) async {
    final gymId = _requireGymId(ref);
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<GymClassModel>(
      ApiEndpoints.gymClassById(GymId(gymId), ClassId(classId)),
      parser: (data) => GymClassModel.fromJson(data as Map<String, dynamic>),
    );
  },
);

final classAttendanceProvider =
    FutureProvider.autoDispose.family<List<UserModel>, String>(
  (ref, classId) async {
    final gymId = _requireGymId(ref);
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<List<UserModel>>(
      ApiEndpoints.gymClassAttendance(GymId(gymId), ClassId(classId)),
      parser: (data) => (data as List)
          .map((e) => memberFromJson(e as Map<String, dynamic>))
          .toList(),
    );
  },
);
