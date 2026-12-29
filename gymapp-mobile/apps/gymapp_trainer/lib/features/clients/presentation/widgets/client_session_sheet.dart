import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../../core/session_status.dart';
import '../../../../core/session_type_l10n.dart';
import '../../../sessions/presentation/pt/record_session/undo_session.dart';
import 'session_status_look.dart';

/// One session of a client: when it was and its state, and what the coach can still do about it:
/// its exercises, its voice report, starting it, or undoing one he recorded today by mistake.
Future<void> showClientSessionSheet(BuildContext page, SessionModel session) => showModalBottomSheet<void>(
      context: page,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ClientSessionSheet(session: session, router: GoRouter.of(page)),
    );

class _ClientSessionSheet extends ConsumerWidget {
  final SessionModel session;
  final GoRouter router;

  const _ClientSessionSheet({required this.session, required this.router});

  String get _status => shownStatusOf(session);

  bool get _isReady => _status == 'confirmed' || _status == 'inprogress';

  /// From ten minutes before its time; while the gym is testing, at any time and before it is confirmed too.
  bool _canStart({required bool testMode}) => testMode
      ? _isReady || _status == 'pending'
      : _isReady && !DateTime.now().isBefore(session.scheduledAt.subtract(const Duration(minutes: 10)));

  void _open(BuildContext context, String location) {
    Navigator.pop(context);
    router.push(location);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._facts(context, isArabic),
            const SizedBox(height: 16),
            ..._reports(context, ref, isArabic),
            ..._start(context, isArabic, canStart: _canStart(testMode: ref.watch(testModeProvider))),
            if (session.canUndo && _isMine(ref)) UndoSessionButton(session: UndoTarget(id: session.id, clientId: session.memberId)),
          ],
        ),
      ),
    );
  }

  bool _isMine(WidgetRef ref) => ref.watch(authProvider).user?.id == session.trainerId;

  List<Widget> _facts(BuildContext context, bool isArabic) {
    final theme = Theme.of(context);
    final look = sessionStatusLook(_status);
    final locale = isArabic ? 'ar' : 'en';
    return [
      Text(
        DateFormat(isArabic ? 'EEEE، d MMMM yyyy' : 'EEEE, MMM dd yyyy', locale).format(session.scheduledAt),
        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Text(
        '${DateFormat('h:mm a', locale).format(session.scheduledAt)} • '
        '${session.durationMinutes} ${isArabic ? 'دقيقة' : 'min'} • '
        '${sessionTypeLabel(session.sessionType, isArabic)}',
      ),
      const SizedBox(height: 8),
      Text(
        '${isArabic ? 'الحالة:' : 'Status:'} ${isArabic ? look.ar : look.en}',
        style: TextStyle(color: look.color),
      ),
      if (session.takenBack case final back?) TakenBackNote(back),
      if ((session.focus ?? '').isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(isArabic ? 'ملاحظة' : 'Note', style: theme.textTheme.labelMedium),
        Text(session.focus!),
      ],
      const SizedBox(height: 8),
      SessionAnswerView(exertion: session.memberExertion, note: session.memberNote),
    ];
  }

  /// What can be written about a session that took place, however long ago: its exercises
  /// (pt.exercise_progress) and a voice report (pt.voice_session_log).
  List<Widget> _reports(BuildContext context, WidgetRef ref, bool isArabic) {
    if (_status != 'completed') return const [];
    final flags = ref.watch(featureFlagsProvider);
    return [
      if (flags.isEnabled(FeatureFlagKeys.ptExerciseProgress) && _isMine(ref)) ...[
        FilledButton.icon(
          key: const ValueKey('session-exercises'),
          icon: const Icon(Icons.fitness_center),
          label: Text(isArabic ? 'تمارين الحصة' : "The session's exercises"),
          onPressed: () => _open(context, AppRoutes.sessionExercisesFor(session.id, session.memberId)),
        ),
        const SizedBox(height: 8),
      ],
      if (flags.isEnabled(FeatureFlagKeys.ptVoiceSessionLog))
        OutlinedButton.icon(
          key: const ValueKey('session-voice-note'),
          icon: const Icon(Icons.mic_none),
          label: Text(VoiceNoteStrings.of(context).recordTitle),
          onPressed: () => _open(context, AppRoutes.sessionVoiceNoteFor(session.id)),
        ),
    ];
  }

  List<Widget> _start(BuildContext context, bool isArabic, {required bool canStart}) {
    if (canStart) {
      return [
        FilledButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: Text(isArabic ? 'ابدأ الحصة' : 'Start session'),
          onPressed: () => _open(context, '/sessions/${session.id}/live'),
        ),
      ];
    }
    if (!_isReady) return const [];
    final theme = Theme.of(context);
    return [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          isArabic ? 'لا يمكن بدء الحصة قبل موعدها' : 'Session cannot start before its scheduled time',
          style: theme.textTheme.bodySmall,
        ),
      ),
    ];
  }
}
