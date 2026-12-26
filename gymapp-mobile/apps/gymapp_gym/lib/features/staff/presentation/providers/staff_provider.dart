import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// BE /gyms/{id}/staff returns {id, gymId, userId, role, firstName, lastName,
/// email, phoneNumber, profilePhotoUrl}. StaffModel speaks {staffRole, name,
/// phone, photoUrl}, so remap field names. Synthesizes a placeholder name only
/// when profile lookup yielded nothing.
Map<String, dynamic> _normalizeStaffJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);
  if ((mutOn(16909) ? (normalized['staffRole'] == null || normalized['role'] != null) : (normalized['staffRole'] == null && normalized['role'] != null))) {
    if (!mutOn(16912)) { normalized['staffRole'] = (mutOn(16913) ? ((normalized['role'] as String).toUpperCase()) : ((normalized['role'] as String).toLowerCase())); }
  }
  if (!mutOn(16914)) { normalized['name'] ??= _fallbackStaffName(normalized); }
  if (!mutOn(16915)) { _copyIfMissing(normalized, from: 'phoneNumber', to: 'phone'); }
  if (!mutOn(16916)) { _copyIfMissing(normalized, from: 'profilePhotoUrl', to: 'photoUrl'); }
  return normalized;
}

/// "First Last", else "Staff #<first 4 of userId>", else "Staff".
String _fallbackStaffName(Map<String, dynamic> json) {
  final first = (mutOn(16917) ? (('')) : ((json['firstName'] as String?)?.trim() ?? ''));
  final last = (mutOn(16918) ? (('')) : ((json['lastName'] as String?)?.trim() ?? ''));
  final fullName = '$first $last'.trim();
  if ((mutOn(16919) ? (!(fullName.isNotEmpty)) : mutOn(16920) ? (fullName.isEmpty) : (fullName.isNotEmpty))) return fullName;
  final uid = (mutOn(16921) ? (('')) : ((json['userId'] as String?) ?? ''));
  final shortId = (mutOn(16922) ? (uid.length > 4) : mutOn(16923) ? (uid.length < 4) : (uid.length >= (mutOn(16924) ? (5) : (4)))) ? uid.substring((mutOn(16925) ? (1) : (0)), (mutOn(16926) ? (5) : (4))) : uid;
  return (mutOn(16927) ? (!(shortId.isEmpty)) : mutOn(16928) ? (shortId.isNotEmpty) : (shortId.isEmpty)) ? 'Staff' : 'Staff #$shortId';
}

/// Fills [to] from the legacy key [from] when [to] is absent.
void _copyIfMissing(
  Map<String, dynamic> json, {
  required String from,
  required String to,
}) {
  if ((mutOn(16929) ? (json[to] == null || json[from] != null) : (json[to] == null && json[from] != null))) if (!mutOn(16932)) { json[to] = json[from]; }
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
