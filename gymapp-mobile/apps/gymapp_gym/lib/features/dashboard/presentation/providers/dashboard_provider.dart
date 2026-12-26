import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../billing/presentation/providers/billing_provider.dart';

// ---------------------------------------------------------------------------
// Dashboard Data Model
// ---------------------------------------------------------------------------
class DashboardData {
  final int activeMembers;
  final double revenueThisMonth;
  final int todayCheckIns;
  final String? memberTrend;
  final String? revenueTrend;
  final List<RevenueDataPoint> revenueChart;
  final List<PeakHourEntry> peakHours;
  final List<TopClassEntry> topClasses;
  final List<AtRiskMember> atRiskMembers;
  final CoachOfMonthData? coachOfMonth;
  final List<ActivityEntry> recentActivity;

  const DashboardData({
    this.activeMembers = 0,
    this.revenueThisMonth = 0,
    this.todayCheckIns = 0,
    this.memberTrend,
    this.revenueTrend,
    this.revenueChart = const [],
    this.peakHours = const [],
    this.topClasses = const [],
    this.atRiskMembers = const [],
    this.coachOfMonth,
    this.recentActivity = const [],
  });
}

class RevenueDataPoint {
  final String label;
  final double amount;

  const RevenueDataPoint({required this.label, required this.amount});

  factory RevenueDataPoint.fromJson(Map<String, dynamic> json) {
    return RevenueDataPoint(
      label: (mutOn(15462) ? (('')) : (json['label'] as String? ?? '')),
      amount: (mutOn(15463) ? ((0)) : ((json['amount'] as num?)?.toDouble() ?? (mutOn(15464) ? (1) : (0)))),
    );
  }
}

class PeakHourEntry {
  final int hour;
  final int dayOfWeek;
  final int count;

  const PeakHourEntry({
    required this.hour,
    required this.dayOfWeek,
    required this.count,
  });

  factory PeakHourEntry.fromJson(Map<String, dynamic> json) {
    return PeakHourEntry(
      hour: (mutOn(15465) ? ((0)) : (json['hour'] as int? ?? (mutOn(15466) ? (1) : (0)))),
      dayOfWeek: (mutOn(15467) ? ((0)) : (json['dayOfWeek'] as int? ?? (mutOn(15468) ? (1) : (0)))),
      count: (mutOn(15469) ? ((0)) : (json['count'] as int? ?? (mutOn(15470) ? (1) : (0)))),
    );
  }
}

class TopClassEntry {
  final String className;
  final String instructorName;
  final int bookings;

  const TopClassEntry({
    required this.className,
    required this.instructorName,
    required this.bookings,
  });

  factory TopClassEntry.fromJson(Map<String, dynamic> json) {
    return TopClassEntry(
      className: (mutOn(15471) ? (('')) : (json['className'] as String? ?? '')),
      instructorName: (mutOn(15472) ? (('')) : (json['instructorName'] as String? ?? '')),
      bookings: (mutOn(15473) ? ((0)) : (json['bookings'] as int? ?? (mutOn(15474) ? (1) : (0)))),
    );
  }
}

class AtRiskMember {
  final String id;
  final String name;
  final String? photoUrl;
  final int daysSinceLastVisit;
  final String? planName;

  const AtRiskMember({
    required this.id,
    required this.name,
    this.photoUrl,
    required this.daysSinceLastVisit,
    this.planName,
  });

  factory AtRiskMember.fromJson(Map<String, dynamic> json) {
    return AtRiskMember(
      id: (mutOn(15475) ? (('')) : (json['id'] as String? ?? '')),
      name: (mutOn(15476) ? (('')) : (json['name'] as String? ?? '')),
      photoUrl: json['photoUrl'] as String?,
      daysSinceLastVisit: (mutOn(15477) ? ((0)) : (json['daysSinceLastVisit'] as int? ?? (mutOn(15478) ? (1) : (0)))),
      planName: json['planName'] as String?,
    );
  }
}

class CoachOfMonthData {
  final String trainerId;
  final String trainerName;
  final String? trainerPhotoUrl;
  final double averageRating;
  final int sessionsCompleted;

  const CoachOfMonthData({
    required this.trainerId,
    required this.trainerName,
    this.trainerPhotoUrl,
    required this.averageRating,
    required this.sessionsCompleted,
  });

  factory CoachOfMonthData.fromJson(Map<String, dynamic> json) {
    return CoachOfMonthData(
      trainerId: (mutOn(15479) ? (('')) : (json['trainerId'] as String? ?? '')),
      trainerName: (mutOn(15480) ? (('')) : (json['trainerName'] as String? ?? '')),
      trainerPhotoUrl: json['trainerPhotoUrl'] as String?,
      averageRating: (mutOn(15481) ? ((0)) : ((json['averageRating'] as num?)?.toDouble() ?? (mutOn(15482) ? (1) : (0)))),
      sessionsCompleted: (mutOn(15483) ? ((0)) : (json['sessionsCompleted'] as int? ?? (mutOn(15484) ? (1) : (0)))),
    );
  }
}

class ActivityEntry {
  final String type;
  final String description;
  final DateTime timestamp;

  const ActivityEntry({
    required this.type,
    required this.description,
    required this.timestamp,
  });

  factory ActivityEntry.fromJson(Map<String, dynamic> json) {
    return ActivityEntry(
      type: (mutOn(15485) ? (('')) : (json['type'] as String? ?? '')),
      description: (mutOn(15486) ? (('')) : (json['description'] as String? ?? '')),
      timestamp: (mutOn(15487) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(15488) ? (('')) : (json['timestamp'] as String? ?? ''))) ??
          DateTime.now())),
    );
  }
}

// ---------------------------------------------------------------------------
// Dashboard Provider
// ---------------------------------------------------------------------------
final dashboardProvider =
    FutureProvider.autoDispose<DashboardData>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  if (gymId.isEmpty) {
    // No active gym yet — return empty data instead of hitting /gyms//analytics
    // (which collapses to /gyms/analytics and 404s).
    return const DashboardData();
  }

  final analyticsFuture = apiClient.get<Map<String, dynamic>>(
    ApiEndpoints.gymAnalyticsByGym(GymId(gymId)),
    parser: (data) => data as Map<String, dynamic>,
  );

  // Peak hours is Pro-gated on the BE. If the plan lacks it, swallow the
  // 403 so the rest of the dashboard still renders — the FeatureGate wrapper
  // around _PeakHoursHeatmap will show the upgrade CTA.
  final peakHoursFuture = apiClient.get<List<PeakHourEntry>>(
    ApiEndpoints.gymPeakHoursByGym(GymId(gymId)),
    queryParameters: {
      'tzOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
    },
    parser: (data) {
      final buckets = (data is Map<String, dynamic>)
          ? data['buckets'] as List<dynamic>?
          : null;
      return buckets
              ?.map((e) => PeakHourEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          <PeakHourEntry>[];
    },
  ).catchError((Object e) {
    if (e is FeatureGatedException ||
        e is NotFoundException ||
        (e is ApiException && e.errorCode == 'PLAN.FEATURE_NOT_AVAILABLE')) {
      return <PeakHourEntry>[];
    }
    throw e;
  });

  final paymentsFuture = apiClient.get<List<PaymentModel>>(
    ApiEndpoints.payments,
    // Only this month's payments: without `from` the 500 newest payments of
    // all time came back and older months could crowd this month out.
    queryParameters: {
      'page': 1,
      'pageSize': 500,
      'from': DateTime(DateTime.now().year, DateTime.now().month)
          .toIso8601String()
          .split('T')
          .first,
    },
    parser: (data) {
      final List<dynamic> list;
      if (data is List) {
        list = data;
      } else if (data is Map<String, dynamic> && data['items'] is List) {
        list = data['items'] as List<dynamic>;
      } else {
        return <PaymentModel>[];
      }
      return list
          .map((e) => PaymentModel.fromJson(e as Map<String, dynamic>))
          .toList();
    },
  ).catchError((Object _) => <PaymentModel>[]);

  final results =
      await Future.wait([analyticsFuture, peakHoursFuture, paymentsFuture]);
  final analyticsData = results[0] as Map<String, dynamic>;
  final peakHours = results[1] as List<PeakHourEntry>;
  final payments = results[2] as List<PaymentModel>;

  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month, 1);
  final revenueThisMonth = payments
      .where((p) =>
          p.status.toLowerCase() == 'completed' &&
          p.createdAt != null &&
          p.createdAt!.isAfter(monthStart))
      .fold<double>(0, (sum, p) => sum + p.amount);

  return DashboardData(
    // BE /gyms/{id}/analytics emits totalMembers/checkInsToday — accept both
    // legacy and current field names so a backend-name change doesn't blank
    // the dashboard.
    activeMembers: (analyticsData['activeMembers'] as int?) ??
        (analyticsData['totalMembers'] as int?) ??
        0,
    revenueThisMonth: (analyticsData['revenueThisMonth'] as num?)?.toDouble() ??
        revenueThisMonth,
    todayCheckIns: (analyticsData['todayCheckIns'] as int?) ??
        (analyticsData['checkInsToday'] as int?) ??
        0,
    memberTrend: analyticsData['memberTrend'] as String?,
    revenueTrend: analyticsData['revenueTrend'] as String?,
    revenueChart: (analyticsData['revenueChart'] as List<dynamic>?)
            ?.map((e) => RevenueDataPoint.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [],
    peakHours: peakHours,
    topClasses: (analyticsData['topClasses'] as List<dynamic>?)
            ?.map((e) => TopClassEntry.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [],
    atRiskMembers: (analyticsData['atRiskMembers'] as List<dynamic>?)
            ?.map((e) => AtRiskMember.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [],
    coachOfMonth: analyticsData['coachOfMonth'] != null
        ? CoachOfMonthData.fromJson(
            analyticsData['coachOfMonth'] as Map<String, dynamic>,
          )
        : null,
    recentActivity: (analyticsData['recentActivity'] as List<dynamic>?)
            ?.map((e) => ActivityEntry.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [],
  );
});
