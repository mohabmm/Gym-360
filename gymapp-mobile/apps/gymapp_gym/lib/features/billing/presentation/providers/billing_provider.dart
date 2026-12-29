import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// Period the revenue screen covers.
enum RevenuePeriod { thisMonth, lastMonth, thisYear }

final revenuePeriodProvider =
    StateProvider<RevenuePeriod>((ref) => RevenuePeriod.thisMonth);

/// First and last day of [period] as `yyyy-MM-dd`, relative to [now].
({String from, String to}) revenuePeriodRange(RevenuePeriod period, DateTime now) {
  String day(DateTime d) => d.toIso8601String().split('T').first;
  switch (period) {
    case RevenuePeriod.thisMonth:
      return (from: day(DateTime(now.year, now.month)), to: day(now));
    case RevenuePeriod.lastMonth:
      return (
        from: day(DateTime(now.year, now.month - 1)),
        to: day(DateTime(now.year, now.month, 0)),
      );
    case RevenuePeriod.thisYear:
      return (from: day(DateTime(now.year)), to: day(now));
  }
}

/// Payments in the selected period, newest page first, with the period's full
/// count. Totals used to be added up from the first 100 payments only, so the
/// revenue figure stopped growing once a gym passed 100 payments.
final paymentsProvider = FutureProvider.autoDispose<
    ({List<PaymentModel> items, int totalCount})>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final range =
      revenuePeriodRange(ref.watch(revenuePeriodProvider), DateTime.now());
  return apiClient.get<({List<PaymentModel> items, int totalCount})>(
    ApiEndpoints.payments,
    queryParameters: {
      'page': 1,
      'pageSize': 100,
      'from': range.from,
      'to': range.to,
    },
    parser: (data) {
      final List<dynamic> list;
      var totalCount = 0;
      if (data is List) {
        list = data;
        totalCount = list.length;
      } else if (data is Map<String, dynamic> && data['items'] is List) {
        list = data['items'] as List<dynamic>;
        totalCount = (data['totalCount'] as num?)?.toInt() ?? list.length;
      } else {
        list = const [];
      }
      return (
        items: list
            .map((e) => PaymentModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalCount: totalCount,
      );
    },
  );
});

/// Completed revenue for the selected period, added up by the server. Null when the answer
/// carries no total: that is not a period with no revenue.
final revenueTotalProvider = FutureProvider.autoDispose<double?>((ref) =>
    fetchRevenueTotal(ref.watch(apiClientProvider), revenuePeriodRange(ref.watch(revenuePeriodProvider), DateTime.now())));

/// Completed revenue between two days, both included.
Future<double?> fetchRevenueTotal(ApiClient api, ({String from, String to}) range) => api.get<double?>(
      ApiEndpoints.revenue,
      queryParameters: {'from': range.from, 'to': range.to},
      parser: (data) => ((data as Map<String, dynamic>)['totalRevenue'] as num?)?.toDouble(),
    );

final packageTemplatesProvider =
    FutureProvider.autoDispose<List<SessionPackageTemplateModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  return apiClient.get<List<SessionPackageTemplateModel>>(
    ApiEndpoints.packageTemplates,
    parser: (data) => (data as List)
        .map((e) => SessionPackageTemplateModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});

/// Every package the gym has, hidden ones included — for the owner/manager screen that
/// edits them. Members and the assign flow only ever see active ones ([packageTemplatesProvider]).
final managedPackageTemplatesProvider =
    FutureProvider.autoDispose<List<SessionPackageTemplateModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  return apiClient.get<List<SessionPackageTemplateModel>>(
    ApiEndpoints.packageTemplates,
    queryParameters: const {'includeInactive': true},
    parser: (data) => (data as List)
        .map((e) => SessionPackageTemplateModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});

Future<List<SessionPackageModel>> _gymPackages(ApiClient api, Map<String, dynamic> which) =>
    // Gym-wide list (scoped by the X-Gym-Id header). `myClientPackages` is the
    // trainer's own-clients view and is always empty for staff.
    api.get<List<SessionPackageModel>>(
      ApiEndpoints.sessionPackages,
      queryParameters: which,
      parser: (data) => (data as List)
          .map((e) => SessionPackageModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

final activePackagesProvider = FutureProvider.autoDispose<List<SessionPackageModel>>(
    (ref) => _gymPackages(ref.watch(apiClientProvider), const {'status': 'Active'}));

/// Packages with money still to come, also the ones whose sessions are all used or whose member was
/// removed: the debt used to disappear with the member.
final owedPackagesProvider = FutureProvider.autoDispose<List<SessionPackageModel>>(
    (ref) => _gymPackages(ref.watch(apiClientProvider), const {'owes': true, 'withLeft': true}));

/// Packages whose rest the desk cancelled, with who did it and why.
final cancelledPackagesProvider = FutureProvider.autoDispose<List<SessionPackageModel>>(
    (ref) => _gymPackages(ref.watch(apiClientProvider), const {'status': 'Cancelled'}));
