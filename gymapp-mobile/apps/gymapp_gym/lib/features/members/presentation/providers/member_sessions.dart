import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// How far back the desk sees a member's sessions: a mistake is found within weeks, not years.
const memberSessionsDays = 90;

/// The sessions a member had lately, newest first, the ones taken back included. Booked ones that
/// did not happen yet are left out.
final memberSessionsProvider = FutureProvider.autoDispose.family<List<SessionModel>, String>((ref, memberId) async {
  final today = DateTime.now();
  final sessions = await ref.watch(apiClientProvider).get<List<SessionModel>>(
        ApiEndpoints.sessions,
        queryParameters: {
          'gymId': ref.watch(currentGymIdProvider),
          'memberId': memberId,
          'from': _day(today.subtract(const Duration(days: memberSessionsDays))),
          'to': _day(today),
          'status': 'Completed',
          'page': 1,
          'pageSize': 100,
        },
        parser: (data) => [
          for (final item in (data as Map)['items'] as List? ?? const [])
            SessionModel.fromJson(Map<String, dynamic>.from(item as Map))
        ],
      );
  return sessions..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
});

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
