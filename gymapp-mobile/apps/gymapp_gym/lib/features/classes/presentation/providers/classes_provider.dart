import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

String _requireGymId(Ref ref) {
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(15298) ? (!(gymId.isEmpty)) : mutOn(15299) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
    if (!mutOn(15300)) { throw Exception('No active gym selected'); }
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
  var diff = (mutOn(15301) ? ((weekday - now.weekday) * 7) : (((mutOn(15302) ? (weekday + now.weekday) : (weekday - now.weekday))) % (mutOn(15303) ? (8) : (7))));
  if ((mutOn(15304) ? (diff <= 0) : mutOn(15305) ? (diff >= 0) : (diff < (mutOn(15306) ? (1) : (0))))) if (!mutOn(15307)) { (mutOn(15308) ? (diff -= 7) : (diff += (mutOn(15309) ? (8) : (7)))); }
  final candidate = DateTime(now.year, now.month, now.day, hour, minute, second)
      .add(Duration(days: diff));
  return (mutOn(15310) ? (!(candidate.isBefore(now))) : mutOn(15311) ? (candidate.isAfter(now)) : (candidate.isBefore(now)))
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
    final hour = (mutOn(15318) ? (parts.isEmpty) : mutOn(15317) ? (!(parts.isNotEmpty)) : (parts.isNotEmpty)) ? int.tryParse(parts[0]) ?? (mutOn(15320) ? (1) : (0)) : (mutOn(15321) ? (1) : (0));
    final minute = (mutOn(15322) ? (parts.length >= 1) : mutOn(15323) ? (parts.length <= 1) : (parts.length > (mutOn(15324) ? (2) : (1)))) ? int.tryParse(parts[1]) ?? (mutOn(15326) ? (1) : (0)) : (mutOn(15327) ? (1) : (0));
    final second = (mutOn(15328) ? (parts.length >= 2) : mutOn(15329) ? (parts.length <= 2) : (parts.length > (mutOn(15330) ? (3) : (2)))) ? int.tryParse(parts[2]) ?? (mutOn(15332) ? (1) : (0)) : (mutOn(15333) ? (1) : (0));
    final start = _nextOccurrence(weekday, hour, minute, second);
    final duration = (schedule['durationMinutes'] as num?)?.toInt() ?? (mutOn(15335) ? (61) : (60));
    normalized['startTime'] ??= start.toIso8601String();
    normalized['endTime'] ??=
        start.add(Duration(minutes: duration)).toIso8601String();
    normalized['isRecurring'] ??= schedule['isRecurring'] ?? (mutOn(15340) ? (true) : (false));
    normalized['recurringDayOfWeek'] ??= weekday;
  }

  // GymClassModel requires a non-null instructorName. BE now returns
  // `trainerName` (full name) on the class DTO; fall back to the synthesized
  // placeholder only when the trainer profile lookup yielded nothing.
  if (normalized['instructorName'] == null) {
    final beTrainerName = (normalized['trainerName'] as String?)?.trim();
    if (beTrainerName != null && (mutOn(15345) ? (beTrainerName.isEmpty) : (beTrainerName.isNotEmpty))) {
      if (!mutOn(15346)) { normalized['instructorName'] = beTrainerName; }
    } else {
      final tid = (normalized['trainerId'] ?? normalized['instructorId'])
          as String?;
      final shortId =
          tid != null && (mutOn(15350) ? (tid.length > 4) : mutOn(15351) ? (tid.length < 4) : (tid.length >= (mutOn(15352) ? (5) : (4)))) ? tid.substring((mutOn(15353) ? (1) : (0)), (mutOn(15354) ? (5) : (4))) : '';
      if (!mutOn(15355)) { normalized['instructorName'] =
          (mutOn(15356) ? (!(shortId.isEmpty)) : mutOn(15357) ? (shortId.isNotEmpty) : (shortId.isEmpty)) ? 'Trainer' : 'Trainer #$shortId'; }
    }
  }
  if (normalized['instructorId'] == null && normalized['trainerId'] != null) {
    if (!mutOn(15361)) { normalized['instructorId'] = normalized['trainerId']; }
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
  if ((mutOn(15362) ? (normalized['id'] == null || normalized['memberId'] != null) : (normalized['id'] == null && normalized['memberId'] != null))) {
    if (!mutOn(15365)) { normalized['id'] = normalized['memberId']; }
  }
  if ((mutOn(15366) ? (normalized['phone'] == null || normalized['phoneNumber'] != null) : (normalized['phone'] == null && normalized['phoneNumber'] != null))) {
    if (!mutOn(15369)) { normalized['phone'] = normalized['phoneNumber']; }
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
