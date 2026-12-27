import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../progress/presentation/providers/exercise_progress_providers.dart';
import '../../../progress/presentation/widgets/member_session_recap.dart';
import '../../../progress/presentation/widgets/member_voice_note_section.dart';
import '../../data/models/scheduling_requests.dart';
import '../providers/scheduling_providers.dart';
import '../session_status_l10n.dart';
import '../../../../core/last_data.dart';

class SessionDetailScreen extends ConsumerWidget {
  final String sessionId;
  const SessionDetailScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(6934) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final asyncSession = ref.watch(sessionDetailProvider(sessionId));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(6935) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الحصة' : 'Session details'),
      ),
      body: TabletBody(child: asyncSession.when(
        skipError: ref.watch(keepLastDataProvider),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: ConnectionErrorText.of(e, isArabic: false) ?? "Couldn't load this session",
          messageAr: ConnectionErrorText.of(e, isArabic: true) ?? 'تعذر تحميل الحصة',
          onRetry: () => ref.invalidate(sessionDetailProvider(sessionId)),
        ),
        data: (s) => _RecapOrDetail(session: s, isArabic: isArabic),
      )),
    );
  }
}

/// A completed session the coach logged (pt.exercise_progress on) opens as the full recap —
/// the same one "My training" shows; anything else keeps the detail rows below.
class _RecapOrDetail extends ConsumerWidget {
  final SessionDetailModel session;
  final bool isArabic;

  const _RecapOrDetail({required this.session, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = _Body(session: session, isArabic: isArabic);
    final recapOn = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress);
    if ((mutOn(6936) ? (!recapOn && session.status.toLowerCase() != 'completed') : ((mutOn(6937) ? (recapOn) : (!recapOn)) || (mutOn(6938) ? (session.status.toLowerCase() == 'completed') : ((mutOn(6939) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) != 'completed'))))) return detail;
    return ref.watch(myExerciseProgressProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => detail,
          data: (board) {
            final summary = (mutOn(6940) ? (board.sessions.where((s) => s.sessionId == session.id).lastOrNull) : (board.sessions.where((s) => (mutOn(6941) ? (s.sessionId != session.id) : (s.sessionId == session.id))).firstOrNull));
            if (summary == null) return detail;
            final strings = ExerciseProgressStrings(isArabic);
            final meta = [
              DateFormat((mutOn(6943) ? (!(isArabic)) : (isArabic)) ? 'EEEE d MMMM · HH:mm' : 'EEE, MMM d · HH:mm', (mutOn(6944) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                  .format(session.scheduledAt),
              '${session.durationMinutes} ${(mutOn(6945) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
              sessionTypeLabel(session.sessionType, isArabic),
            ].join(' · ');
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(meta, key: const Key('session_meta_line'), style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                MemberSessionRecap(
                  board: board,
                  session: summary,
                  strings: strings,
                  feedbackSent: session.memberLog != null,
                ),
                if ((mutOn(6947) ? (!(_hasExtraNotes(session.trainerLog))) : (_hasExtraNotes(session.trainerLog)))) ...[
                  const SizedBox(height: 12),
                  _TrainerLogCard(log: session.trainerLog!, isArabic: isArabic),
                ],
              ],
            );
          },
        );
  }

  /// Technique notes / areas to improve: coach notes the recap card doesn't already show.
  static bool _hasExtraNotes(SessionTrainerLogModel? log) =>
      log != null &&
      ((log.techniqueNotes?.trim().isNotEmpty ?? (mutOn(6952) ? (true) : (false))) || (log.areasToImprove?.trim().isNotEmpty ?? (mutOn(6954) ? (true) : (false))));
}

class _Body extends ConsumerWidget {
  final SessionDetailModel session;
  final bool isArabic;

  const _Body({required this.session, required this.isArabic});

  /// The coach who ran the session: the one on the member's packages, else the membership's
  /// assigned coach. Null when neither names them (the row is then left out).
  String? _trainerName(WidgetRef ref) {
    String? clean(String? s) => s == null || (mutOn(6957) ? (s.trim().isNotEmpty) : (s.trim().isEmpty)) ? null : s.trim();
    final packages = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
    final fromPackage =
        packages.where((p) => (mutOn(6959) ? (p.trainerId != session.trainerId) : (p.trainerId == session.trainerId))).map((p) => clean(p.trainerName)).whereType<String>().firstOrNull;
    if (fromPackage != null) return fromPackage;
    final memberships = ref.watch(authProvider).valueOrNull?.user?.gymMemberships ?? const <GymMembershipModel>[];
    final fromMembership = memberships
        .where((m) => (mutOn(6962) ? (m.assignedTrainerId != session.trainerId) : (m.assignedTrainerId == session.trainerId)))
        .map((m) => clean(m.assignedTrainerName))
        .whereType<String>()
        .firstOrNull;
    return fromMembership ?? ref.watch(myCoachNameProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(gymSessionPolicyProvider).valueOrNull;
    final windowHours = policy?.cancellationWindowHours ?? 24;
    final canCancel = _canCancelNow(windowHours);
    final pastWindow = (mutOn(6963) ? (_statusCancellable(session.status) || !canCancel) : (_statusCancellable(session.status) && (mutOn(6964) ? (canCancel) : (!canCancel))));
    final showProgressLink = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SummaryCard(session: session, coach: _trainerName(ref), isArabic: isArabic),
        if ((mutOn(6965) ? (!(session.exerciseLogs.isNotEmpty)) : mutOn(6966) ? (session.exerciseLogs.isEmpty) : (session.exerciseLogs.isNotEmpty))) ...[
          const SizedBox(height: 24),
          Text(
            (mutOn(6967) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Exercises',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...(() {
            final sorted = [...session.exerciseLogs]
              ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
            return sorted
                .map((log) => _ExerciseLogTile(log: log, isArabic: isArabic));
          })(),
          if ((mutOn(6968) ? (!(showProgressLink)) : (showProgressLink)))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.exerciseProgress),
                icon: const Icon(Icons.trending_up, size: 18),
                label: Text((mutOn(6969) ? (!(isArabic)) : (isArabic)) ? 'شاهد تقدمك في كل تمرين' : 'See your progress on every exercise'),
              ),
            ),
        ],
        if ((mutOn(6970) ? (session.status.toLowerCase() != 'completed') : ((mutOn(6971) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'completed'))) ...[
          const SizedBox(height: 16),
          MemberVoiceNoteSection(sessionId: session.id),
        ],
        if (session.trainerLog != null) ...[
          const SizedBox(height: 24),
          Text(
            (mutOn(6973) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات المدرب' : 'Trainer Notes',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _TrainerLogCard(log: session.trainerLog!, isArabic: isArabic),
        ],
        const SizedBox(height: 16),
        if ((mutOn(6974) ? (!(canCancel)) : (canCancel)))
          OutlinedButton.icon(
            onPressed: () => _cancel(context, ref),
            icon: const Icon(Icons.cancel_outlined),
            label: Text((mutOn(6975) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحجز' : 'Cancel booking'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
          ),
        if ((mutOn(6976) ? (!(pastWindow)) : (pastWindow)))
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              (mutOn(6977) ? (!(isArabic)) : (isArabic))
                  ? 'لا يمكن إلغاء الحصة إلا قبل $windowHours ساعة من موعدها'
                  : 'Sessions can only be cancelled at least $windowHours hours before their scheduled time',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if ((mutOn(6978) ? (session.status.toLowerCase() != 'completed') : ((mutOn(6979) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'completed'))) ...[
          FilledButton.icon(
            onPressed: session.memberLog != null
                ? null
                : () => context.push(AppRoutes.sessionFeedback
                    .replaceFirst(':sessionId', session.id)),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(session.memberLog != null
                ? ((mutOn(6982) ? (!(isArabic)) : (isArabic)) ? 'تم التقييم' : 'Already rated')
                : ((mutOn(6983) ? (!(isArabic)) : (isArabic)) ? 'أضف تقييمك' : 'Add feedback')),
          ),
        ],
      ],
    );
  }

  bool _statusCancellable(String s) {
    final v = (mutOn(6984) ? (s.toUpperCase()) : (s.toLowerCase()));
    return (mutOn(6985) ? (v == 'scheduled' || v == 'confirmed' && v == 'pending') : ((mutOn(6986) ? (v == 'scheduled' && v == 'confirmed') : ((mutOn(6987) ? (v != 'scheduled') : (v == 'scheduled')) || (mutOn(6988) ? (v != 'confirmed') : (v == 'confirmed')))) || (mutOn(6989) ? (v != 'pending') : (v == 'pending'))));
  }

  /// True only when status is cancellable AND we are still outside the gym's
  /// cancellation window. The window comes from the per-gym session policy
  /// (default 24h, configurable by staff).
  bool _canCancelNow(int windowHours) {
    if ((mutOn(6990) ? (_statusCancellable(session.status)) : (!_statusCancellable(session.status)))) return (mutOn(6991) ? (true) : (false));
    final earliestForbidden =
        session.scheduledAt.subtract(Duration(hours: windowHours));
    return (mutOn(6992) ? (DateTime.now().isAfter(earliestForbidden)) : (DateTime.now().isBefore(earliestForbidden)));
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'إلغاء الحجز' : 'Cancel session'),
        content: Text(isArabic
            ? 'هل تريد إلغاء هذه الحصة؟'
            : 'Cancel this session?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isArabic ? 'تراجع' : 'Keep')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isArabic ? 'إلغاء' : 'Cancel')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final userId = ref.read(authProvider).valueOrNull?.user?.id;
      if (userId == null) throw Exception('Not signed in');
      final repo = ref.read(schedulingRepositoryProvider);
      await repo.cancelSession(
        SessionCancellation(sessionId: session.id, cancelledBy: userId),
      );
      ref.invalidate(upcomingSessionsListProvider);
      ref.invalidate(mySessionsAllProvider);
      ref.invalidate(sessionDetailProvider(session.id));
      if (context.mounted) context.pop();
    } catch (e) {
      ref.invalidate(upcomingSessionsListProvider);
      ref.invalidate(mySessionsAllProvider);
      ref.invalidate(sessionDetailProvider(session.id));
      if (context.mounted) {
        final msg = e.toString().contains('InvalidStatusTransition')
            ? (isArabic
                ? 'تعذر إلغاء الحصة بسبب تغير حالتها'
                : 'Cannot cancel — session status has changed')
            : (ConnectionErrorText.of(e, isArabic: isArabic) ??
                (isArabic ? 'تعذر إلغاء الحجز، حاول مرة أخرى.' : 'Could not cancel. Please try again.'));
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }
}

class _ExerciseLogTile extends StatelessWidget {
  final SessionExerciseLogModel log;
  final bool isArabic;
  const _ExerciseLogTile({required this.log, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = (mutOn(7019) ? (isArabic || (log.exerciseNameAr?.trim().isNotEmpty ?? false)) : (isArabic && ((mutOn(7020) ? (log.exerciseNameAr?.trim().isEmpty) : (log.exerciseNameAr?.trim().isNotEmpty)) ?? (mutOn(7021) ? (true) : (false)))))
        ? log.exerciseNameAr!
        : log.exerciseName;

    // Reps may be "10" or per-set CSV "10,8,8". Render the per-set breakdown
    // when present so trainee sees what trainer actually logged.
    final repsRaw = log.reps.trim();
    final perSet = (mutOn(7022) ? (!(repsRaw.contains(','))) : (repsRaw.contains(',')))
        ? repsRaw.split(',').map((s) => s.trim()).where((s) => (mutOn(7023) ? (s.isEmpty) : (s.isNotEmpty))).toList()
        : <String>[];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: theme.colorScheme.primary,
                child: Text(
                  '${log.orderIndex + 1}',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onPrimary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(name,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if ((mutOn(7024) ? (!(log.setEntries.isNotEmpty)) : mutOn(7025) ? (log.setEntries.isEmpty) : (log.setEntries.isNotEmpty)))
            for (final (i, set) in log.setEntries.indexed)
              _SetLine(index: i, set: set, timed: (mutOn(7026) ? (log.measure != 'time') : (log.measure == 'time')), isArabic: isArabic)
          else ...[
            _kv(theme, (mutOn(7027) ? (!(isArabic)) : (isArabic)) ? 'المجموعات' : 'Sets', '${log.sets}'),
            _kv(
              theme,
              (mutOn(7028) ? (!(isArabic)) : (isArabic)) ? 'التكرارات' : 'Reps',
              (mutOn(7029) ? (!(perSet.isEmpty)) : mutOn(7030) ? (perSet.isNotEmpty) : (perSet.isEmpty)) ? repsRaw : perSet.join(' • '),
            ),
            if (log.weight != null)
              _kv(
                theme,
                (mutOn(7032) ? (!(isArabic)) : (isArabic)) ? 'الوزن' : 'Weight',
                '${_fmtWeight(log.weight!)} ${(mutOn(7033) ? (!(isArabic)) : (isArabic)) ? 'كجم' : 'kg'}',
              ),
          ],
          if ((mutOn(7034) ? (log.notes != null || log.notes!.trim().isNotEmpty) : (log.notes != null && (mutOn(7036) ? (log.notes!.trim().isEmpty) : (log.notes!.trim().isNotEmpty))))) ...[
            const SizedBox(height: 4),
            _kv(theme, (mutOn(7037) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes', log.notes!.trim()),
          ],
        ],
      ),
    );
  }

  Widget _kv(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(label,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: theme.hintColor)),
          ),
          Expanded(
            child: Text(value, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  String _fmtWeight(double w) => _formatWeight(w);

  static String _formatWeight(double w) =>
      (mutOn(7038) ? (w != w.truncateToDouble()) : (w == w.truncateToDouble())) ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
}

/// One set as the coach logged it — "S2   10 × 70 kg" or "S1   0:45" — with the coach's note on
/// that set underneath.
class _SetLine extends StatelessWidget {
  final int index;
  final ExerciseSetEntryModel set;
  final bool timed;
  final bool isArabic;
  const _SetLine({required this.index, required this.set, required this.timed, required this.isArabic});

  String get _amount {
    final kg = set.weight == null ? null : '${_ExerciseLogTile._formatWeight(set.weight!)} ${(mutOn(7040) ? (!(isArabic)) : (isArabic)) ? 'كجم' : 'kg'}';
    if ((mutOn(7041) ? (!(timed)) : (timed))) {
      final s = set.seconds ?? 0;
      final time = (mutOn(7042) ? (s <= 60) : mutOn(7043) ? (s >= 60) : (s < 60)) ? '$s${(mutOn(7044) ? (!(isArabic)) : (isArabic)) ? 'ث' : 's'}' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
      return kg == null ? time : '$time + $kg';
    }
    final reps = '${set.reps ?? 0} ${(mutOn(7046) ? (!(isArabic)) : (isArabic)) ? 'عدة' : 'reps'}';
    return kg == null ? reps : '$reps × $kg';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: Text((mutOn(7048) ? (!(isArabic)) : (isArabic)) ? 'م${index + 1}' : 'S${index + 1}',
                style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_amount, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                if ((mutOn(7049) ? (!(set.hasNote)) : (set.hasNote)))
                  Text(set.note!, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrainerLogCard extends StatelessWidget {
  final SessionTrainerLogModel log;
  final bool isArabic;
  const _TrainerLogCard({required this.log, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = <(String, String)>[];
    void add(String label, String? value) {
      if (value != null && (mutOn(7052) ? (value.trim().isEmpty) : (value.trim().isNotEmpty))) {
        if (!mutOn(7053)) { entries.add((label, value.trim())); }
      }
    }

    if (!mutOn(7054)) { add((mutOn(7055) ? (!(isArabic)) : (isArabic)) ? 'الملاحظات' : 'Feedback', log.feedback); }
    if (!mutOn(7056)) { add((mutOn(7057) ? (!(isArabic)) : (isArabic)) ? 'الأداء الفعلي مقابل المخطط' : 'Actual vs planned',
        log.actualVsPlanned); }
    if (!mutOn(7058)) { add((mutOn(7059) ? (!(isArabic)) : (isArabic)) ? 'التمارين المنفذة' : 'Exercises performed',
        log.exercisesPerformed); }
    if (!mutOn(7060)) { add((mutOn(7061) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات على الأداء' : 'Technique notes',
        log.techniqueNotes); }
    if (!mutOn(7062)) { add((mutOn(7063) ? (!(isArabic)) : (isArabic)) ? 'نقاط التحسين' : 'Areas to improve', log.areasToImprove); }
    if (!mutOn(7064)) { add((mutOn(7065) ? (!(isArabic)) : (isArabic)) ? 'تركيز الحصة الجاية' : 'Next session focus',
        log.nextSessionFocus); }
    if (log.clientEffortRating != null) {
      if (!mutOn(7067)) { add((mutOn(7068) ? (!(isArabic)) : (isArabic)) ? 'تقييم المجهود' : 'Effort rating',
          '${log.clientEffortRating}/5'); }
    }

    if ((mutOn(7069) ? (!(entries.isEmpty)) : mutOn(7070) ? (entries.isNotEmpty) : (entries.isEmpty))) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          (mutOn(7071) ? (!(isArabic)) : (isArabic))
              ? 'لم يضف المدرب أي ملاحظات'
              : 'Trainer did not add any notes',
          style: theme.textTheme.bodySmall,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, value) in entries) ...[
            Text(label,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: theme.hintColor)),
            const SizedBox(height: 2),
            Text(value, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// The session at a glance: its date on a tile, then who ran it, what kind it was and how it stands.
class _SummaryCard extends StatelessWidget {
  final SessionDetailModel session;

  /// Null when nothing names the coach.
  final String? coach;
  final bool isArabic;

  const _SummaryCard({required this.session, required this.coach, required this.isArabic});

  /// Done, but the coach recorded no exercises: say where the numbers will come from.
  bool get _awaitsNumbers => (mutOn(7072) ? (session.status.toLowerCase() == 'completed' || session.exerciseLogs.isEmpty) : ((mutOn(7073) ? (session.status.toLowerCase() != 'completed') : ((mutOn(7074) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'completed')) && (mutOn(7075) ? (session.exerciseLogs.isNotEmpty) : (session.exerciseLogs.isEmpty))));

  String get _locale => (mutOn(7076) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final at = session.scheduledAt;
    final focus = session.focus?.trim() ?? '';
    return AppCard(
      key: const Key('session_summary_card'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(DateFormat((mutOn(7077) ? (!(isArabic)) : (isArabic)) ? 'EEEE d MMMM yyyy' : 'EEEE, MMM d, yyyy', _locale).format(at),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
            '${DateFormat('h:mm a', _locale).format(at)} · ${session.durationMinutes} ${(mutOn(7078) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
            style: text.bodySmall?.copyWith(color: context.mutedText),
          ),
          const SizedBox(height: 12),
          if (coach != null) _Fact(icon: Icons.person_outline_rounded, label: (mutOn(7080) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Coach', value: coach!),
          _Fact(
            icon: Icons.fitness_center_rounded,
            label: (mutOn(7081) ? (!(isArabic)) : (isArabic)) ? 'النوع' : 'Type',
            value: sessionTypeLabel(session.sessionType, isArabic),
          ),
          _Fact(
            icon: Icons.task_alt_rounded,
            label: (mutOn(7082) ? (!(isArabic)) : (isArabic)) ? 'الحالة' : 'Status',
            value: sessionStatusLabel(session.status, isArabic),
          ),
          if ((mutOn(7083) ? (!(focus.isNotEmpty)) : mutOn(7084) ? (focus.isEmpty) : (focus.isNotEmpty))) _Fact(icon: Icons.flag_outlined, label: (mutOn(7085) ? (!(isArabic)) : (isArabic)) ? 'التركيز' : 'Focus', value: focus),
          if ((mutOn(7086) ? (!(_awaitsNumbers)) : (_awaitsNumbers))) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('session_no_numbers_note'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.softFill, borderRadius: BorderRadius.circular(14)),
              child: Text(
                (mutOn(7087) ? (!(isArabic)) : (isArabic))
                    ? 'أرقام الحصة (التمارين والأوزان) بتظهر هنا لما مدربك يسجّلها.'
                    : 'The numbers of this session (exercises and weights) show here once your coach records them.',
                style: text.bodySmall?.copyWith(color: context.mutedText),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One labelled fact of the summary card; a long value wraps under its label's line.
class _Fact extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _Fact({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: context.mutedText),
          const SizedBox(width: 8),
          Text(label, style: text.bodyMedium?.copyWith(color: context.mutedText)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value, textAlign: TextAlign.end, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
