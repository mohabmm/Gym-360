import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';

/// The plan a coach sent a client after the free trial, as he wrote it.
class SentTrialPlan {
  final String note;
  final int sessions;
  final DateTime sentAt;

  const SentTrialPlan({required this.note, required this.sessions, required this.sentAt});

  factory SentTrialPlan.fromJson(Map<String, dynamic> json) => SentTrialPlan(
        note: json['note'] as String? ?? '',
        sessions: (json['recommendedSessions'] as num?)?.toInt() ?? 0,
        sentAt: DateTime.tryParse(json['sentAt'] as String? ?? '') ?? DateTime.now(),
      );

  /// «26 ديسمبر»
  String day(bool isArabic) =>
      DateFormat('d MMMM', isArabic ? 'ar' : 'en').format(DateFormatter.apiUtcToLocal(sentAt));

  Map<String, dynamic> toJson() => {'note': note, 'recommendedSessions': sessions};
}

/// Plans sent since the app opened, by the trial's package: a site that does not tell yet what was
/// sent still shows it until the app is closed.
final plansSentNowProvider = StateProvider<Map<String, SentTrialPlan>>((ref) => const {});

/// The plans this coach sent, by the trial's package.
final sentTrialPlansProvider = FutureProvider.autoDispose<Map<String, SentTrialPlan>>((ref) async {
  final now = ref.watch(plansSentNowProvider);
  final api = ref.watch(apiClientProvider);
  ref.watch(activeGymIdProvider); // read again for another gym
  try {
    return {...await _sent(api), ...now};
  } on ApiException catch (e) {
    // 404: an older server. Switched off for the gym: the button is not there either.
    if (e.statusCode == 404 || e is FeatureDisabledException) return now;
    rethrow;
  }
});

Future<Map<String, SentTrialPlan>> _sent(ApiClient api) => api.get<Map<String, SentTrialPlan>>(
      ApiEndpoints.sentTrialRecaps,
      parser: (data) => {
        for (final plan in (data as List<dynamic>).cast<Map<String, dynamic>>())
          plan['packageId'] as String: SentTrialPlan.fromJson(plan),
      },
    );

/// How many sessions the packages this gym sells have, fewest first. A coach who suggests one of them
/// suggests what the client finds on the next page. The usual sizes where the gym has none yet.
final sellableSessionCountsProvider = FutureProvider.autoDispose<List<int>>((ref) async {
  final gymId = ref.watch(activeGymIdProvider);
  final counts = await ref.watch(apiClientProvider).get<List<int>>(
        ApiEndpoints.packageTemplates,
        queryParameters: {if (gymId != null) 'gymId': gymId},
        parser: (data) => {
          for (final template in (data as List<dynamic>).cast<Map<String, dynamic>>())
            if ((template['isActive'] as bool? ?? true) && template['sessionCount'] is num)
              (template['sessionCount'] as num).toInt(),
        }.toList()
          ..sort(),
      );
  return counts.isEmpty ? recommendableSessionCounts : counts;
});
