import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// BE /gyms/{id}/staff returns {id, gymId, userId, role, firstName, lastName,
/// email, phoneNumber, profilePhotoUrl}. StaffModel speaks {staffRole, name,
/// phone, photoUrl}, so remap field names. Synthesizes a placeholder name only
/// when profile lookup yielded nothing.
Map<String, dynamic> _normalizeStaffJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);
  if ((mutOn(17707) ? (normalized['staffRole'] == null || normalized['role'] != null) : (normalized['staffRole'] == null && normalized['role'] != null))) {
    if (!mutOn(17710)) { normalized['staffRole'] = (mutOn(17711) ? ((normalized['role'] as String).toUpperCase()) : ((normalized['role'] as String).toLowerCase())); }
  }
  if (!mutOn(17712)) { normalized['name'] ??= _fallbackStaffName(normalized); }
  if (!mutOn(17713)) { _copyIfMissing(normalized, from: 'phoneNumber', to: 'phone'); }
  if (!mutOn(17714)) { _copyIfMissing(normalized, from: 'profilePhotoUrl', to: 'photoUrl'); }
  return normalized;
}

/// "First Last", else "Staff #<first 4 of userId>", else "Staff".
String _fallbackStaffName(Map<String, dynamic> json) {
  final first = (mutOn(17715) ? (('')) : ((json['firstName'] as String?)?.trim() ?? ''));
  final last = (mutOn(17716) ? (('')) : ((json['lastName'] as String?)?.trim() ?? ''));
  final fullName = '$first $last'.trim();
  if ((mutOn(17717) ? (!(fullName.isNotEmpty)) : mutOn(17718) ? (fullName.isEmpty) : (fullName.isNotEmpty))) return fullName;
  final uid = (mutOn(17719) ? (('')) : ((json['userId'] as String?) ?? ''));
  final shortId = (mutOn(17720) ? (uid.length > 4) : mutOn(17721) ? (uid.length < 4) : (uid.length >= (mutOn(17722) ? (5) : (4)))) ? uid.substring((mutOn(17723) ? (1) : (0)), (mutOn(17724) ? (5) : (4))) : uid;
  return (mutOn(17725) ? (!(shortId.isEmpty)) : mutOn(17726) ? (shortId.isNotEmpty) : (shortId.isEmpty)) ? 'Staff' : 'Staff #$shortId';
}

/// Fills [to] from the legacy key [from] when [to] is absent.
void _copyIfMissing(
  Map<String, dynamic> json, {
  required String from,
  required String to,
}) {
  if ((mutOn(17727) ? (json[to] == null || json[from] != null) : (json[to] == null && json[from] != null))) if (!mutOn(17730)) { json[to] = json[from]; }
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
