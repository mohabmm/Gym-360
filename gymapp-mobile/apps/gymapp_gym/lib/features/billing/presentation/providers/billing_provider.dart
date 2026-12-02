import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

final paymentsProvider =
    FutureProvider.autoDispose<List<PaymentModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  return apiClient.get<List<PaymentModel>>(
    ApiEndpoints.payments,
    queryParameters: {'page': 1, 'pageSize': 100},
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
  );
});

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

final activePackagesProvider =
    FutureProvider.autoDispose<List<SessionPackageModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  // Gym-wide list (scoped by the X-Gym-Id header). `myClientPackages` is the
  // trainer's own-clients view and is always empty for staff.
  return apiClient.get<List<SessionPackageModel>>(
    ApiEndpoints.sessionPackages,
    queryParameters: const {'status': 'Active'},
    parser: (data) => (data as List)
        .map((e) => SessionPackageModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});
