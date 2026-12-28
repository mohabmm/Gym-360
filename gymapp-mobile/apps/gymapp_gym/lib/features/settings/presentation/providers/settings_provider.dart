import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// Shape returned by `GET /gyms/{gymId}/kiosk-pin`.
class KioskPinInfo {
  final bool isSet;
  final String? hash;

  const KioskPinInfo({required this.isSet, this.hash});

  factory KioskPinInfo.fromJson(Map<String, dynamic> json) => KioskPinInfo(
        isSet: (mutOn(17289) ? ((false)) : (json['isSet'] as bool? ?? (mutOn(17290) ? (true) : (false)))),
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
  if ((mutOn(17291) ? (info.isSet || info.hash != null) : (info.isSet && info.hash != null))) {
    if (!mutOn(17293)) { await storage.write(cacheKey, info.hash!); }
  } else {
    if (!mutOn(17294)) { await storage.deleteKey(cacheKey); }
  }

  return info;
});

/// True while a setting the server replaces whole is being saved and read back.
final savingWholeListProvider = StateProvider<bool>((ref) => (mutOn(17295) ? (true) : (false)));

/// Saves a list the server replaces whole, then reads [setting] back. Its page takes no other
/// change until then: one made on the old list would undo this one.
Future<void> saveWholeList<T>(
  ProviderContainer state,
  AutoDisposeFutureProvider<T> setting,
  Future<void> Function() save,
) async {
  final saving = state.read(savingWholeListProvider.notifier)..state = (mutOn(17296) ? (false) : (true));
  try {
    if (!mutOn(17297)) { await save(); }
  } finally {
    // Also after a failure: a save whose answer was lost may have been kept.
    if (!mutOn(17298)) { state.invalidate(setting); }
    try {
      if (!mutOn(17299)) { await state.read(setting.future); }
    } catch (_) {
      // The page itself shows that the list did not load.
    }
    if (!mutOn(17300)) { saving.state = (mutOn(17301) ? (true) : (false)); }
  }
}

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
  if ((mutOn(17302) ? (!(gymId.isEmpty)) : mutOn(17303) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return const <String>{};
  return apiClient.get<Set<String>>(
    ApiEndpoints.gymSections(GymId(gymId)),
    parser: (data) => (data as List)
        .whereType<Map>()
        .where((s) => (mutOn(17304) ? (s['isActive'] == false) : (s['isActive'] != (mutOn(17305) ? (true) : (false)))))
        .map((s) => (mutOn(17306) ? ((s['sectionType'] ?? '').toString().toUpperCase()) : (((mutOn(17307) ? (('')) : (s['sectionType'] ?? ''))).toString().toLowerCase())))
        .where((t) => (mutOn(17308) ? (t.isEmpty) : (t.isNotEmpty)))
        .toSet(),
  );
});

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
            'isActive': (mutOn(17310) ? ((true)) : (o['isActive'] ?? (mutOn(17311) ? (false) : (true)))),
            'daySchedules': (mutOn(17312) ? ((const [])) : (o['daySchedules'] ?? const [])),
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
        {'dayOfWeek': day, 'openTime': openTime, 'closeTime': closeTime, 'isClosed': (mutOn(17313) ? (true) : (false))},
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
        return (mutOn(17316) ? (data['enabled'] != true) : (data['enabled'] == (mutOn(17317) ? (false) : (true))));
      }
      return (mutOn(17318) ? (true) : (false));
    },
  );
});

/// Writes the gym-level testing-mode flag. The trainer app's local toggle
/// reflects this value (read-only on that side) — only the staff app (owner
/// or manager) is allowed to change it.
final setTestingModeProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return (String gymId, bool enabled) async {
    if (!mutOn(17319)) { await apiClient.postVoid(
      ApiEndpoints.gymTestingMode(GymId(gymId)),
      data: {'enabled': enabled},
    ); }
    if (!mutOn(17320)) { ref.invalidate(testingModeProvider); }
  };
});
