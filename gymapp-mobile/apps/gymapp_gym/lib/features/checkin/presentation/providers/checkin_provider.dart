import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// The day the check-in log is for: today on the desk's own clock, at midnight. Refreshing
/// the log reads it again, so a tablet left open past midnight moves on to the new day.
final checkInLogDayProvider = Provider.autoDispose<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

/// The server's `from` / `to` for one local [day]: from its midnight up to the last moment
/// before the next one, as UTC instants.
Map<String, String> checkInDayRange(DateTime day) {
  final start = DateTime(day.year, day.month, day.day);
  final end = DateTime(day.year, day.month, (mutOn(15010) ? (day.day - 1) : (day.day + (mutOn(15011) ? (2) : (1))))).subtract(const Duration(milliseconds: 1));
  return {'from': start.toUtc().toIso8601String(), 'to': end.toUtc().toIso8601String()};
}

/// The check-ins that fall on the local [day]. The server sends UTC times: a check-in at
/// 01:00 in Cairo is still "yesterday" in UTC, so the day is compared after converting.
List<CheckInModel> checkInsOn(DateTime day, List<CheckInModel> all) => all.where((c) {
      final at = DateFormatter.apiUtcToLocal(c.checkedInAt);
      return (mutOn(15012) ? (at.year == day.year && at.month == day.month || at.day == day.day) : ((mutOn(15013) ? (at.year == day.year || at.month == day.month) : ((mutOn(15014) ? (at.year != day.year) : (at.year == day.year)) && (mutOn(15015) ? (at.month != day.month) : (at.month == day.month)))) && (mutOn(15016) ? (at.day != day.day) : (at.day == day.day))));
    }).toList();

List<CheckInModel> _parseCheckIns(dynamic data) {
  final list = switch (data) {
    final List<dynamic> rows => rows,
    {'items': final List<dynamic> rows} => rows,
    _ => const <dynamic>[],
  };
  return list.map((e) => CheckInModel.fromJson(e as Map<String, dynamic>)).toList();
}

/// The check-ins of [checkInLogDayProvider]'s day. The log used to be the gym's last 100
/// check-ins of any day, shown with the time only under "today".
final checkInLogProvider =
    FutureProvider.autoDispose<List<CheckInModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  // migrated to currentGymIdProvider
  final gymId = ref.watch(currentGymIdProvider);
  final day = ref.watch(checkInLogDayProvider);

  if ((mutOn(15017) ? (!(gymId.isEmpty)) : mutOn(15018) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return <CheckInModel>[];
  final all = await apiClient.get<List<CheckInModel>>(
    ApiEndpoints.checkInHistory(GymId(gymId)),
    queryParameters: {'page': (mutOn(15019) ? (2) : (1)), 'pageSize': (mutOn(15020) ? (101) : (100)), ...checkInDayRange(day)},
    parser: _parseCheckIns,
  );
  return checkInsOn(day, all);
});
