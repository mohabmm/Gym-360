import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// BE /gyms/{id}/staff returns {id, gymId, userId, role, firstName, lastName,
/// email, phoneNumber, profilePhotoUrl}. StaffModel speaks {staffRole, name,
/// phone, photoUrl}, so remap field names. Synthesizes a placeholder name only
/// when profile lookup yielded nothing.
Map<String, dynamic> _normalizeStaffJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);
  if ((mutOn(17271) ? (normalized['staffRole'] == null || normalized['role'] != null) : (normalized['staffRole'] == null && normalized['role'] != null))) {
    if (!mutOn(17274)) { normalized['staffRole'] = (mutOn(17275) ? ((normalized['role'] as String).toUpperCase()) : ((normalized['role'] as String).toLowerCase())); }
  }
  if (!mutOn(17276)) { normalized['name'] ??= _fallbackStaffName(normalized); }
  if (!mutOn(17277)) { _copyIfMissing(normalized, from: 'phoneNumber', to: 'phone'); }
  if (!mutOn(17278)) { _copyIfMissing(normalized, from: 'profilePhotoUrl', to: 'photoUrl'); }
  return normalized;
}

/// "First Last", else "Staff #<first 4 of userId>", else "Staff".
String _fallbackStaffName(Map<String, dynamic> json) {
  final first = (mutOn(17279) ? (('')) : ((json['firstName'] as String?)?.trim() ?? ''));
  final last = (mutOn(17280) ? (('')) : ((json['lastName'] as String?)?.trim() ?? ''));
  final fullName = '$first $last'.trim();
  if ((mutOn(17281) ? (!(fullName.isNotEmpty)) : mutOn(17282) ? (fullName.isEmpty) : (fullName.isNotEmpty))) return fullName;
  final uid = (mutOn(17283) ? (('')) : ((json['userId'] as String?) ?? ''));
  final shortId = (mutOn(17284) ? (uid.length > 4) : mutOn(17285) ? (uid.length < 4) : (uid.length >= (mutOn(17286) ? (5) : (4)))) ? uid.substring((mutOn(17287) ? (1) : (0)), (mutOn(17288) ? (5) : (4))) : uid;
  return (mutOn(17289) ? (!(shortId.isEmpty)) : mutOn(17290) ? (shortId.isNotEmpty) : (shortId.isEmpty)) ? 'Staff' : 'Staff #$shortId';
}

/// Fills [to] from the legacy key [from] when [to] is absent.
void _copyIfMissing(
  Map<String, dynamic> json, {
  required String from,
  required String to,
}) {
  if ((mutOn(17291) ? (json[to] == null || json[from] != null) : (json[to] == null && json[from] != null))) if (!mutOn(17294)) { json[to] = json[from]; }
}

final staffListProvider =
    FutureProvider.autoDispose<List<StaffModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);

  return apiClient.get<List<StaffModel>>(
    ApiEndpoints.gymStaff(GymId(gymId)),
    parser: (data) => (data as List)
        .map((e) => StaffModel.fromJson(_normalizeStaffJson(e as Map<String, dynamic>)))
        .toList(),
  );
});
