import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// Shape returned by `GET /gyms/{gymId}/kiosk-pin`.
class KioskPinInfo {
  final bool isSet;
  final String? hash;

  const KioskPinInfo({required this.isSet, this.hash});

  factory KioskPinInfo.fromJson(Map<String, dynamic> json) => KioskPinInfo(
        isSet: (mutOn(16607) ? ((false)) : (json['isSet'] as bool? ?? (mutOn(16608) ? (true) : (false)))),
        hash: json['hash'] as String?,
      );
}

/// Pulls kiosk PIN state (including hash for offline verify) and caches the
/// hash in secure storage keyed by gymId. Callers should `ref.invalidate(...)`
/// this provider after mutations.
final kioskPinInfoProvider =
    FutureProvider.autoDispose<KioskPinInfo>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = GymId(ref.watch(currentGymIdProvider));
  final storage = ref.watch(secureStorageProvider);

  final info = await apiClient.get<KioskPinInfo>(
    ApiEndpoints.kioskPin(gymId),
    parser: (data) => KioskPinInfo.fromJson(data as Map<String, dynamic>),
  );

  // Cache hash for offline exit. Delete the key when no PIN is set so a stale
  // hash never survives a "remove PIN" action on another device.
  final cacheKey = SecureStorageKey.kioskPinHash(gymId);
  if ((mutOn(16609) ? (info.isSet || info.hash != null) : (info.isSet && info.hash != null))) {
    if (!mutOn(16611)) { await storage.write(cacheKey, info.hash!); }
  } else {
    if (!mutOn(16612)) { await storage.deleteKey(cacheKey); }
  }

  return info;
});

final gymSettingsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<Map<String, dynamic>>(
    ApiEndpoints.gymById(GymId(gymId)),
    parser: (data) => data as Map<String, dynamic>,
  );
});

// GET /gyms/{id}/sections → [{ id, sectionType: Mens|Womens|Mixed, name, isActive }].
// Resolves to the lower-cased types that are currently active.
final gymSectionsProvider =
    FutureProvider.autoDispose<Set<String>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if ((mutOn(16613) ? (!(gymId.isEmpty)) : mutOn(16614) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const <String>{};
  return apiClient.get<Set<String>>(
    ApiEndpoints.gymSections(GymId(gymId)),
    parser: (data) => (data as List)
        .whereType<Map>()
        .where((s) => (mutOn(16615) ? (s['isActive'] == false) : (s['isActive'] != (mutOn(16616) ? (true) : (false)))))
        .map((s) => (mutOn(16617) ? ((s['sectionType'] ?? '').toString().toUpperCase()) : (((mutOn(16618) ? (('')) : (s['sectionType'] ?? ''))).toString().toLowerCase())))
        .where((t) => (mutOn(16619) ? (t.isEmpty) : (t.isNotEmpty)))
        .toSet(),
  );
});

// No dedicated seasonal-hours sub-resource endpoint exists on the backend.
/// Seasonal hour overrides (Ramadan, holidays). The backend keeps them as one
/// list: GET reads it, PUT replaces it.
final gymSeasonalHoursProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<List<Map<String, dynamic>>>(
    ApiEndpoints.gymSeasonalHours(GymId(gymId)),
    parser: (data) => data is List
        ? data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : const <Map<String, dynamic>>[],
  );
});

/// Saves the whole list of seasonal overrides, in the shape PUT expects.
Future<void> saveSeasonalHours(
  ApiClient apiClient,
  String gymId,
  List<Map<String, dynamic>> overrides,
) {
  return apiClient.put<void>(
    ApiEndpoints.gymSeasonalHours(GymId(gymId)),
    data: {
      'overrides': [
        for (final o in overrides)
          {
            'name': o['name'],
            'startDate': o['startDate'],
            'endDate': o['endDate'],
            'isActive': (mutOn(16621) ? ((true)) : (o['isActive'] ?? (mutOn(16622) ? (false) : (true)))),
            'daySchedules': (mutOn(16623) ? ((const [])) : (o['daySchedules'] ?? const [])),
          },
      ],
    },
    parser: (_) {},
  );
}

/// The same opening and closing time for every day of the week.
List<Map<String, dynamic>> everyDaySchedule(String openTime, String closeTime) => [
      for (final day in const [
        'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
      ])
        {'dayOfWeek': day, 'openTime': openTime, 'closeTime': closeTime, 'isClosed': (mutOn(16624) ? (true) : (false))},
    ];

final gymSessionPoliciesProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<Map<String, dynamic>>(
    ApiEndpoints.gymSessionPolicy(GymId(gymId)),
    parser: (data) => data as Map<String, dynamic>,
  );
});

// Amenities live inside the main gym document. Fetch GET /gyms/{id} and extract.
final gymAmenitiesProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<List<String>>(
    ApiEndpoints.gymById(GymId(gymId)),
    parser: (data) {
      final map = data as Map<String, dynamic>;
      final amenities = map['amenities'];
      if (amenities == null) return <String>[];
      return (amenities as List).map((e) => e.toString()).toList();
    },
  );
});

// No dedicated operating-hours sub-resource endpoint exists on the backend.
final gymOperatingHoursProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((_) async =>
        const <String, dynamic>{});

/// Reads the gym-level testing-mode flag (early_session_start override).
/// Owner/manager can flip it via [setTestingModeProvider]; receptionists are 403.
final testingModeProvider =
    FutureProvider.autoDispose<bool>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  return apiClient.get<bool>(
    ApiEndpoints.gymTestingMode(GymId(gymId)),
    parser: (data) {
      if (data is Map<String, dynamic>) {
        return (mutOn(16627) ? (data['enabled'] != true) : (data['enabled'] == (mutOn(16628) ? (false) : (true))));
      }
      return (mutOn(16629) ? (true) : (false));
    },
  );
});

/// Writes the gym-level testing-mode flag. The trainer app's local toggle
/// reflects this value (read-only on that side) — only the staff app (owner
/// or manager) is allowed to change it.
final setTestingModeProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return (String gymId, bool enabled) async {
    if (!mutOn(16630)) { await apiClient.postVoid(
      ApiEndpoints.gymTestingMode(GymId(gymId)),
      data: {'enabled': enabled},
    ); }
    if (!mutOn(16631)) { ref.invalidate(testingModeProvider); }
  };
});
