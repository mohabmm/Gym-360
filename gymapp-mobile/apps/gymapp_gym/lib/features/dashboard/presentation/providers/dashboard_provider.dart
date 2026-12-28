import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../billing/presentation/providers/billing_provider.dart';

/// The numbers on the home page of a gym with the analytics module on.
class DashboardData {
  final int members;
  final int todayCheckIns;

  /// This month's money as the server adds it up. Null when it did not load: that is not a
  /// month with no money.
  final double? revenueThisMonth;
  final List<PeakHourEntry> peakHours;

  const DashboardData({
    this.members = 0,
    this.todayCheckIns = 0,
    this.revenueThisMonth,
    this.peakHours = const [],
  });
}

/// Check-ins in one hour of one day of the week (0 = Sunday), over the last weeks.
class PeakHourEntry {
  final int hour;
  final int dayOfWeek;
  final int count;

  const PeakHourEntry({required this.hour, required this.dayOfWeek, required this.count});

  factory PeakHourEntry.fromJson(Map<String, dynamic> json) => PeakHourEntry(
        hour: (mutOn(16340) ? ((0)) : (json['hour'] as int? ?? (mutOn(16341) ? (1) : (0)))),
        dayOfWeek: (mutOn(16342) ? ((0)) : (json['dayOfWeek'] as int? ?? (mutOn(16343) ? (1) : (0)))),
        count: (mutOn(16344) ? ((0)) : (json['count'] as int? ?? (mutOn(16345) ? (1) : (0)))),
      );
}

/// Whether this desk sees the gym's money: a manager or the owner, in a gym with the money
/// module on.
final seesRevenueProvider = Provider.autoDispose<bool>((ref) {
  final role = (mutOn(16346) ? (('')) : (ref.watch(staffRoleProvider) ?? ''));
  return (mutOn(16347) ? (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.gymFinance)) ||
      StaffPermissions.hasPermission(role, StaffPermission.viewRevenue)) : (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.gymFinance)) &&
      StaffPermissions.hasPermission(role, StaffPermission.viewRevenue)));
});

/// GymAnalyticsResponse, the busy hours and this month's money.
final dashboardProvider = FutureProvider.autoDispose<DashboardData>((ref) async {
  final api = ref.watch(apiClientProvider);
  final gymId = GymId(ref.watch(currentGymIdProvider));
  if ((mutOn(16348) ? (!('$gymId'.isEmpty)) : mutOn(16349) ? ('$gymId'.isNotEmpty) : ('$gymId'.isEmpty))) return const DashboardData();

  final numbers = api.get<Map<String, dynamic>>(
    ApiEndpoints.gymAnalyticsByGym(gymId),
    parser: (data) => data as Map<String, dynamic>,
  );
  final (analytics, peakHours, revenue) = await (
    numbers,
    _peakHours(api, gymId),
    (mutOn(16350) ? (!(ref.watch(seesRevenueProvider))) : (ref.watch(seesRevenueProvider))) ? _revenueThisMonth(api) : Future<double?>.value(),
  ).wait;
  return DashboardData(
    members: (mutOn(16351) ? ((0)) : (analytics['totalMembers'] as int? ?? (mutOn(16352) ? (1) : (0)))),
    todayCheckIns: (mutOn(16353) ? ((0)) : (analytics['checkInsToday'] as int? ?? (mutOn(16354) ? (1) : (0)))),
    revenueThisMonth: revenue,
    peakHours: peakHours,
  );
});

/// The busy hours belong to some plans only, and are an extra on the page: without them
/// the rest still shows.
Future<List<PeakHourEntry>> _peakHours(ApiClient api, GymId gymId) => api.get<List<PeakHourEntry>>(
      ApiEndpoints.gymPeakHoursByGym(gymId),
      queryParameters: {'tzOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes},
      parser: (data) => [
        for (final bucket in (mutOn(16355) ? ((const [])) : ((data as Map<String, dynamic>)['buckets'] as List<dynamic>? ?? const [])))
          PeakHourEntry.fromJson(bucket as Map<String, dynamic>),
      ],
    ).catchError((Object _) => const <PeakHourEntry>[]);

Future<double?> _revenueThisMonth(ApiClient api) {
  final month = revenuePeriodRange(RevenuePeriod.thisMonth, DateTime.now());
  return fetchRevenueTotal(api, month).catchError((Object _) => null);
}
