import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

String _requireGymId(Ref ref) {
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(15217) ? (!(gymId.isEmpty)) : mutOn(15218) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
    if (!mutOn(15219)) { throw Exception('No active gym selected'); }
  }
  return gymId;
}

const _kDayOfWeekIndex = <String, int>{
  'monday': DateTime.monday,
  'tuesday': DateTime.tuesday,
  'wednesday': DateTime.wednesday,
  'thursday': DateTime.thursday,
  'friday': DateTime.friday,
  'saturday': DateTime.saturday,
  'sunday': DateTime.sunday,
};

DateTime _nextOccurrence(int weekday, int hour, int minute, int second) {
  final now = DateTime.now();
  var diff = (mutOn(15220) ? ((weekday - now.weekday) * 7) : (((mutOn(15221) ? (weekday + now.weekday) : (weekday - now.weekday))) % (mutOn(15222) ? (8) : (7))));
  if ((mutOn(15223) ? (diff <= 0) : mutOn(15224) ? (diff >= 0) : (diff < (mutOn(15225) ? (1) : (0))))) if (!mutOn(15226)) { (mutOn(15227) ? (diff -= 7) : (diff += (mutOn(15228) ? (8) : (7)))); }
  final candidate = DateTime(now.year, now.month, now.day, hour, minute, second)
      .add(Duration(days: diff));
  return (mutOn(15229) ? (!(candidate.isBefore(now))) : mutOn(15230) ? (candidate.isAfter(now)) : (candidate.isBefore(now)))
      ? candidate.add(const Duration(days: 7))
      : candidate;
}

/// BE /gyms/{id}/classes returns a nested-schedule shape; the Flutter
/// GymClassModel expects flat startTime/endTime + instructorName. Map the
/// response so a single fromJson can consume it.
Map<String, dynamic> _normalizeClassJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);

  final schedule = json['schedule'];
  if (schedule is Map<String, dynamic>) {
    final dayName = (schedule['dayOfWeek'] as String?)?.toLowerCase() ?? '';
    final weekday = _kDayOfWeekIndex[dayName] ?? DateTime.monday;
    final timeStr = (schedule['startTime'] as String?) ?? '00:00:00';
    final parts = timeStr.split(':');
    final hour = (mutOn(15237) ? (parts.isEmpty) : mutOn(15236) ? (!(parts.isNotEmpty)) : (parts.isNotEmpty)) ? int.tryParse(parts[0]) ?? (mutOn(15239) ? (1) : (0)) : (mutOn(15240) ? (1) : (0));
    final minute = (mutOn(15241) ? (parts.length >= 1) : mutOn(15242) ? (parts.length <= 1) : (parts.length > (mutOn(15243) ? (2) : (1)))) ? int.tryParse(parts[1]) ?? (mutOn(15245) ? (1) : (0)) : (mutOn(15246) ? (1) : (0));
    final second = (mutOn(15247) ? (parts.length >= 2) : mutOn(15248) ? (parts.length <= 2) : (parts.length > (mutOn(15249) ? (3) : (2)))) ? int.tryParse(parts[2]) ?? (mutOn(15251) ? (1) : (0)) : (mutOn(15252) ? (1) : (0));
    final start = _nextOccurrence(weekday, hour, minute, second);
    final duration = (schedule['durationMinutes'] as num?)?.toInt() ?? (mutOn(15254) ? (61) : (60));
    normalized['startTime'] ??= start.toIso8601String();
    normalized['endTime'] ??=
        start.add(Duration(minutes: duration)).toIso8601String();
    normalized['isRecurring'] ??= schedule['isRecurring'] ?? (mutOn(15259) ? (true) : (false));
    normalized['recurringDayOfWeek'] ??= weekday;
  }

  // GymClassModel requires a non-null instructorName. BE now returns
  // `trainerName` (full name) on the class DTO; fall back to the synthesized
  // placeholder only when the trainer profile lookup yielded nothing.
  if (normalized['instructorName'] == null) {
    final beTrainerName = (normalized['trainerName'] as String?)?.trim();
    if (beTrainerName != null && (mutOn(15264) ? (beTrainerName.isEmpty) : (beTrainerName.isNotEmpty))) {
      if (!mutOn(15265)) { normalized['instructorName'] = beTrainerName; }
    } else {
      final tid = (normalized['trainerId'] ?? normalized['instructorId'])
          as String?;
      final shortId =
          tid != null && (mutOn(15269) ? (tid.length > 4) : mutOn(15270) ? (tid.length < 4) : (tid.length >= (mutOn(15271) ? (5) : (4)))) ? tid.substring((mutOn(15272) ? (1) : (0)), (mutOn(15273) ? (5) : (4))) : '';
      if (!mutOn(15274)) { normalized['instructorName'] =
          (mutOn(15275) ? (!(shortId.isEmpty)) : mutOn(15276) ? (shortId.isNotEmpty) : (shortId.isEmpty)) ? 'Trainer' : 'Trainer #$shortId'; }
    }
  }
  if (normalized['instructorId'] == null && normalized['trainerId'] != null) {
    if (!mutOn(15280)) { normalized['instructorId'] = normalized['trainerId']; }
  }

  return normalized;
}

final classesProvider =
    FutureProvider.autoDispose<List<GymClassModel>>((ref) async {
  final gymId = _requireGymId(ref);
  final apiClient = ref.watch(apiClientProvider);
  return apiClient.get<List<GymClassModel>>(
    ApiEndpoints.gymClasses(GymId(gymId)),
    parser: (data) => (data as List)
        .map((e) => GymClassModel.fromJson(_normalizeClassJson(e as Map<String, dynamic>)))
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
      parser: (data) => GymClassModel.fromJson(
          _normalizeClassJson(data as Map<String, dynamic>)),
    );
  },
);

/// BE returns a MemberDto shape (memberId, phoneNumber). UserModel expects
/// (id, phone). Mirror the normalization used by members_provider.
Map<String, dynamic> _normalizeMemberJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);
  if ((mutOn(15281) ? (normalized['id'] == null || normalized['memberId'] != null) : (normalized['id'] == null && normalized['memberId'] != null))) {
    if (!mutOn(15284)) { normalized['id'] = normalized['memberId']; }
  }
  if ((mutOn(15285) ? (normalized['phone'] == null || normalized['phoneNumber'] != null) : (normalized['phone'] == null && normalized['phoneNumber'] != null))) {
    if (!mutOn(15288)) { normalized['phone'] = normalized['phoneNumber']; }
  }
  return normalized;
}

final classAttendanceProvider =
    FutureProvider.autoDispose.family<List<UserModel>, String>(
  (ref, classId) async {
    final gymId = _requireGymId(ref);
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<List<UserModel>>(
      ApiEndpoints.gymClassAttendance(GymId(gymId), ClassId(classId)),
      parser: (data) => (data as List)
          .map((e) =>
              UserModel.fromJson(_normalizeMemberJson(e as Map<String, dynamic>)))
          .toList(),
    );
  },
);

final classWaitlistProvider =
    FutureProvider.autoDispose.family<List<UserModel>, String>(
  (ref, classId) async {
    final gymId = _requireGymId(ref);
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<List<UserModel>>(
      ApiEndpoints.gymClassWaitlist(GymId(gymId), ClassId(classId)),
      parser: (data) => (data as List)
          .map((e) =>
              UserModel.fromJson(_normalizeMemberJson(e as Map<String, dynamic>)))
          .toList(),
    );
  },
);
