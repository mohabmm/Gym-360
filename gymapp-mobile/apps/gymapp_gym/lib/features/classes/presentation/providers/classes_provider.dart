import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../class_week.dart';
import '../../../members/presentation/providers/members_provider.dart';

String _requireGymId(Ref ref) {
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(16158) ? (!(gymId.isEmpty)) : mutOn(16159) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
    if (!mutOn(16160)) { throw Exception('No active gym selected'); }
  }
  return gymId;
}

final classesProvider =
    FutureProvider.autoDispose<List<GymClassModel>>((ref) async {
  final gymId = _requireGymId(ref);
  final apiClient = ref.watch(apiClientProvider);
  return apiClient.get<List<GymClassModel>>(
    ApiEndpoints.gymClasses(GymId(gymId)),
    parser: (data) => inWeekOrder([
      for (final row in data as List) GymClassModel.fromJson(row as Map<String, dynamic>),
    ]),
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
