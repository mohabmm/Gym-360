import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/desk_ui.dart';
import '../../../billing/presentation/corrections/package_correction_texts.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../providers/member_sessions.dart';
import 'take_session_back.dart';

/// The member's last sessions, on their page: when, with whom, and the way to take one back that
/// was recorded by mistake.
class MemberSessionsCard extends ConsumerStatefulWidget {
  final String memberId;

  const MemberSessionsCard({super.key, required this.memberId});

  @override
  ConsumerState<MemberSessionsCard> createState() => _MemberSessionsCardState();
}

class _MemberSessionsCardState extends ConsumerState<MemberSessionsCard> {
  static const _shownFirst = 3;

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final loaded = ref.watch(memberSessionsProvider(widget.memberId));
    return AppCard(
      key: const ValueKey('member-sessions'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isArabic ? 'آخر الحصص' : 'Latest sessions',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          ...loaded.when(
            data: (sessions) => _rows(sessions, isArabic),
            loading: () => const [LinearProgressIndicator()],
            error: (_, __) => [
              TextButton(
                onPressed: () => ref.invalidate(memberSessionsProvider(widget.memberId)),
                child: Text(isArabic ? 'ما قدرناش نجيب الحصص. جرّب تاني' : 'Could not load the sessions. Try again'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _rows(List<SessionModel> sessions, bool isArabic) {
    if (sessions.isEmpty) return [Text(isArabic ? 'مفيش حصص لسه' : 'No sessions yet')];
    return [
      for (final session in _all ? sessions : sessions.take(_shownFirst)) _SessionLine(session: session, isArabic: isArabic),
      if (!_all && sessions.length > _shownFirst)
        TextButton(
          onPressed: () => setState(() => _all = true),
          child: Text(isArabic ? 'اعرض كل الحصص (${sessions.length})' : 'Show all (${sessions.length})'),
        ),
    ];
  }
}

class _SessionLine extends ConsumerWidget {
  final SessionModel session;
  final bool isArabic;

  const _SessionLine({required this.session, required this.isArabic});

  static const _states = <String, ({String ar, String en})>{
    'disputed': (ar: 'عليها اعتراض', en: 'Disputed'),
    'confirmed': (ar: 'متأكدة', en: 'Confirmed'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coach = ref.watch(trainersProvider).valueOrNull?.where((t) => t.id == session.trainerId).firstOrNull;
    final day = DateFormat('EEE d MMM · h:mm a', isArabic ? 'ar' : 'en').format(session.scheduledAt);
    final state = _states[session.memberConfirmation.toLowerCase()];
    final about = [
      if (coach != null) asName('${coach.firstName} ${coach.lastName}'.trim()),
      if (state != null) isArabic ? state.ar : state.en,
    ].join(' · ');
    final isTakenBack = session.memberConfirmation.toLowerCase() == 'reversed';
    return ListTile(
      key: ValueKey('member-session-${session.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(day, style: TextStyle(decoration: isTakenBack ? TextDecoration.lineThrough : null)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (about.isNotEmpty) Text(about),
          if (isTakenBack) TakenBackNote(session.takenBack ?? const SessionTakenBackModel()),
          SessionAnswerView(exertion: session.memberExertion, note: session.memberNote),
        ],
      ),
      trailing: isTakenBack || !ref.watch(mayCorrectProvider)
          ? null
          : TextButton(
              key: ValueKey('take-back-${session.id}'),
              onPressed: () => takeSessionBack(context, session, day: day),
              child: Text(isArabic ? 'رجّعها' : 'Take back'),
            ),
    );
  }
}
