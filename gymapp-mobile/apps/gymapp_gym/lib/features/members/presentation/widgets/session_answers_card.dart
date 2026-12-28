import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// The member's last sessions they said something about (the last month), newest first.
final memberSessionAnswersProvider = FutureProvider.autoDispose.family<List<SessionModel>, String>((ref, memberId) async {
  final sessions = await ref.watch(apiClientProvider).get<List<SessionModel>>(
        ApiEndpoints.sessions,
        queryParameters: {'memberId': memberId, 'status': 'Completed', 'page': 1, 'pageSize': 100},
        parser: (data) => [
          for (final item in (data is Map ? data['items'] : data) as List? ?? const [])
            SessionModel.fromJson(item as Map<String, dynamic>),
        ],
      );
  return sessions.where((s) => SessionAnswerView.hasAny(s.memberExertion, s.memberNote)).toList()
    ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
});

/// "What the member said after their sessions" on the desk's and the owner's page of a member.
/// Nothing while there is nothing to read.
class SessionAnswersCard extends ConsumerWidget {
  final String memberId;

  const SessionAnswersCard({super.key, required this.memberId});

  static const _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answers = ref.watch(memberSessionAnswersProvider(memberId)).valueOrNull ?? const <SessionModel>[];
    if (answers.isEmpty) return const SizedBox.shrink();
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(isArabic ? 'رأي العميل بعد الحصص' : 'What the member said after sessions',
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        for (final session in answers.take(_shown)) ...[
          const SizedBox(height: 10),
          Text(DateFormatter.formatShort(session.scheduledAt), style: text.labelSmall),
          SessionAnswerView(exertion: session.memberExertion, note: session.memberNote),
        ],
      ]),
    );
  }
}
