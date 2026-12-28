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
import '../cancel_booking.dart';
import '../providers/scheduling_providers.dart';
import '../session_status_l10n.dart';
import '../../../../core/last_data.dart';

class SessionDetailScreen extends ConsumerWidget {
  final String sessionId;
  const SessionDetailScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(6793) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final asyncSession = ref.watch(sessionDetailProvider(sessionId));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(6794) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الحصة' : 'Session details'),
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
    if ((mutOn(6795) ? (!recapOn && session.status.toLowerCase() != 'completed') : ((mutOn(6796) ? (recapOn) : (!recapOn)) || (mutOn(6797) ? (session.status.toLowerCase() == 'completed') : ((mutOn(6798) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) != 'completed'))))) return detail;
    return ref.watch(myExerciseProgressProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => detail,
          data: (board) {
            final summary = (mutOn(6799) ? (board.sessions.where((s) => s.sessionId == session.id).lastOrNull) : (board.sessions.where((s) => (mutOn(6800) ? (s.sessionId != session.id) : (s.sessionId == session.id))).firstOrNull));
            if (summary == null) return detail;
            final strings = ExerciseProgressStrings(isArabic);
            final meta = [
              DateFormat((mutOn(6802) ? (!(isArabic)) : (isArabic)) ? 'EEEE d MMMM · HH:mm' : 'EEE, MMM d · HH:mm', (mutOn(6803) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                  .format(session.scheduledAt),
              '${session.durationMinutes} ${(mutOn(6804) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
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
                if ((mutOn(6806) ? (!(_hasExtraNotes(session.trainerLog))) : (_hasExtraNotes(session.trainerLog)))) ...[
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
      ((log.techniqueNotes?.trim().isNotEmpty ?? (mutOn(6811) ? (true) : (false))) || (log.areasToImprove?.trim().isNotEmpty ?? (mutOn(6813) ? (true) : (false))));
}

class _Body extends ConsumerWidget {
  final SessionDetailModel session;
  final bool isArabic;

  const _Body({required this.session, required this.isArabic});

  /// The coach who ran the session: the one on the member's packages, else the membership's
  /// assigned coach. Null when neither names them (the row is then left out).
  String? _trainerName(WidgetRef ref) {
    String? clean(String? s) => s == null || (mutOn(6816) ? (s.trim().isNotEmpty) : (s.trim().isEmpty)) ? null : s.trim();
    final packages = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
    final fromPackage =
        packages.where((p) => (mutOn(6818) ? (p.trainerId != session.trainerId) : (p.trainerId == session.trainerId))).map((p) => clean(p.trainerName)).whereType<String>().firstOrNull;
    if (fromPackage != null) return fromPackage;
    final memberships = ref.watch(authProvider).valueOrNull?.user?.gymMemberships ?? const <GymMembershipModel>[];
    final fromMembership = memberships
        .where((m) => (mutOn(6821) ? (m.assignedTrainerId != session.trainerId) : (m.assignedTrainerId == session.trainerId)))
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
    final pastWindow = (mutOn(6822) ? (_statusCancellable(session.status) || !canCancel) : (_statusCancellable(session.status) && (mutOn(6823) ? (canCancel) : (!canCancel))));
    final showProgressLink = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SummaryCard(session: session, coach: _trainerName(ref), isArabic: isArabic),
        if ((mutOn(6824) ? (!(session.exerciseLogs.isNotEmpty)) : mutOn(6825) ? (session.exerciseLogs.isEmpty) : (session.exerciseLogs.isNotEmpty))) ...[
          const SizedBox(height: 24),
          Text(
            (mutOn(6826) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Exercises',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...(() {
            final sorted = [...session.exerciseLogs]
              ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
            return sorted
                .map((log) => _ExerciseLogTile(log: log, isArabic: isArabic));
          })(),
          if ((mutOn(6827) ? (!(showProgressLink)) : (showProgressLink)))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.exerciseProgress),
                icon: const Icon(TrendIcons.up, size: 18),
                label: Text((mutOn(6828) ? (!(isArabic)) : (isArabic)) ? 'شاهد تقدمك في كل تمرين' : 'See your progress on every exercise'),
              ),
            ),
        ],
        if ((mutOn(6829) ? (session.status.toLowerCase() != 'completed') : ((mutOn(6830) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'completed'))) ...[
          const SizedBox(height: 16),
          MemberVoiceNoteSection(sessionId: session.id),
        ],
        if (session.trainerLog != null) ...[
          const SizedBox(height: 24),
          Text(
            (mutOn(6832) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات المدرب' : 'Trainer Notes',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _TrainerLogCard(log: session.trainerLog!, isArabic: isArabic),
        ],
        const SizedBox(height: 16),
        if ((mutOn(6833) ? (!(canCancel)) : (canCancel)))
          OutlinedButton.icon(
            onPressed: () => _cancel(context, ref),
            icon: const Icon(Icons.cancel_outlined),
            label: Text((mutOn(6834) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحجز' : 'Cancel booking'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
          ),
        if ((mutOn(6835) ? (!(pastWindow)) : (pastWindow)))
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              (mutOn(6836) ? (!(isArabic)) : (isArabic))
                  ? 'لا يمكن إلغاء الحصة إلا قبل $windowHours ساعة من موعدها'
                  : 'Sessions can only be cancelled at least $windowHours hours before their scheduled time',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if ((mutOn(6837) ? (session.status.toLowerCase() != 'completed') : ((mutOn(6838) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'completed'))) ...[
          FilledButton.icon(
            onPressed: session.memberLog?.rating != null
                ? null
                : () => context.push(AppRoutes.sessionFeedback
                    .replaceFirst(':sessionId', session.id)),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(session.memberLog?.rating != null
                ? ((mutOn(6841) ? (!(isArabic)) : (isArabic)) ? 'تم التقييم' : 'Already rated')
                : ((mutOn(6842) ? (!(isArabic)) : (isArabic)) ? 'أضف تقييمك' : 'Add feedback')),
          ),
        ],
      ],
    );
  }

  bool _statusCancellable(String s) {
    final v = (mutOn(6843) ? (s.toUpperCase()) : (s.toLowerCase()));
    return (mutOn(6844) ? (v == 'scheduled' || v == 'confirmed' && v == 'pending') : ((mutOn(6845) ? (v == 'scheduled' && v == 'confirmed') : ((mutOn(6846) ? (v != 'scheduled') : (v == 'scheduled')) || (mutOn(6847) ? (v != 'confirmed') : (v == 'confirmed')))) || (mutOn(6848) ? (v != 'pending') : (v == 'pending'))));
  }

  /// True only when status is cancellable AND we are still outside the gym's
  /// cancellation window. The window comes from the per-gym session policy
  /// (default 24h, configurable by staff).
  bool _canCancelNow(int windowHours) {
    if ((mutOn(6849) ? (_statusCancellable(session.status)) : (!_statusCancellable(session.status)))) return (mutOn(6850) ? (true) : (false));
    final earliestForbidden =
        session.scheduledAt.subtract(Duration(hours: windowHours));
    return (mutOn(6851) ? (DateTime.now().isAfter(earliestForbidden)) : (DateTime.now().isBefore(earliestForbidden)));
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final cancelled = await cancelBooking(context, ref, session.id);
    if ((mutOn(6852) ? (cancelled || context.mounted) : (cancelled && context.mounted))) if (!mutOn(6853)) { context.pop(); }
  }
}

class _ExerciseLogTile extends StatelessWidget {
  final SessionExerciseLogModel log;
  final bool isArabic;
  const _ExerciseLogTile({required this.log, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = (mutOn(6854) ? (isArabic || (log.exerciseNameAr?.trim().isNotEmpty ?? false)) : (isArabic && ((mutOn(6855) ? (log.exerciseNameAr?.trim().isEmpty) : (log.exerciseNameAr?.trim().isNotEmpty)) ?? (mutOn(6856) ? (true) : (false)))))
        ? log.exerciseNameAr!
        : log.exerciseName;

    // Reps may be "10" or per-set CSV "10,8,8". Render the per-set breakdown
    // when present so trainee sees what trainer actually logged.
    final repsRaw = log.reps.trim();
    final perSet = (mutOn(6857) ? (!(repsRaw.contains(','))) : (repsRaw.contains(',')))
        ? repsRaw.split(',').map((s) => s.trim()).where((s) => (mutOn(6858) ? (s.isEmpty) : (s.isNotEmpty))).toList()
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
          if ((mutOn(6859) ? (!(log.setEntries.isNotEmpty)) : mutOn(6860) ? (log.setEntries.isEmpty) : (log.setEntries.isNotEmpty)))
            for (final (i, set) in log.setEntries.indexed)
              _SetLine(index: i, set: set, timed: (mutOn(6861) ? (log.measure != 'time') : (log.measure == 'time')), isArabic: isArabic)
          else ...[
            _kv(theme, (mutOn(6862) ? (!(isArabic)) : (isArabic)) ? 'المجموعات' : 'Sets', '${log.sets}'),
            _kv(
              theme,
              (mutOn(6863) ? (!(isArabic)) : (isArabic)) ? 'التكرارات' : 'Reps',
              (mutOn(6864) ? (!(perSet.isEmpty)) : mutOn(6865) ? (perSet.isNotEmpty) : (perSet.isEmpty)) ? repsRaw : perSet.join(' • '),
            ),
            if (log.weight != null)
              _kv(
                theme,
                (mutOn(6867) ? (!(isArabic)) : (isArabic)) ? 'الوزن' : 'Weight',
                '${_fmtWeight(log.weight!)} ${(mutOn(6868) ? (!(isArabic)) : (isArabic)) ? 'كجم' : 'kg'}',
              ),
          ],
          if ((mutOn(6869) ? (log.notes != null || log.notes!.trim().isNotEmpty) : (log.notes != null && (mutOn(6871) ? (log.notes!.trim().isEmpty) : (log.notes!.trim().isNotEmpty))))) ...[
            const SizedBox(height: 4),
            _kv(theme, (mutOn(6872) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes', log.notes!.trim()),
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
      (mutOn(6873) ? (w != w.truncateToDouble()) : (w == w.truncateToDouble())) ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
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
    final kg = set.weight == null ? null : '${_ExerciseLogTile._formatWeight(set.weight!)} ${(mutOn(6875) ? (!(isArabic)) : (isArabic)) ? 'كجم' : 'kg'}';
    if ((mutOn(6876) ? (!(timed)) : (timed))) {
      final s = set.seconds ?? 0;
      final time = (mutOn(6877) ? (s <= 60) : mutOn(6878) ? (s >= 60) : (s < 60)) ? '$s${(mutOn(6879) ? (!(isArabic)) : (isArabic)) ? 'ث' : 's'}' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
      return kg == null ? time : '$time + $kg';
    }
    final reps = '${set.reps ?? 0} ${(mutOn(6881) ? (!(isArabic)) : (isArabic)) ? 'عدة' : 'reps'}';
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
            child: Text((mutOn(6883) ? (!(isArabic)) : (isArabic)) ? 'م${index + 1}' : 'S${index + 1}',
                style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_amount, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                if ((mutOn(6884) ? (!(set.hasNote)) : (set.hasNote)))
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
      if (value != null && (mutOn(6887) ? (value.trim().isEmpty) : (value.trim().isNotEmpty))) {
        if (!mutOn(6888)) { entries.add((label, value.trim())); }
      }
    }

    if (!mutOn(6889)) { add((mutOn(6890) ? (!(isArabic)) : (isArabic)) ? 'الملاحظات' : 'Feedback', log.feedback); }
    if (!mutOn(6891)) { add((mutOn(6892) ? (!(isArabic)) : (isArabic)) ? 'الأداء الفعلي مقابل المخطط' : 'Actual vs planned',
        log.actualVsPlanned); }
    if (!mutOn(6893)) { add((mutOn(6894) ? (!(isArabic)) : (isArabic)) ? 'التمارين المنفذة' : 'Exercises performed',
        log.exercisesPerformed); }
    if (!mutOn(6895)) { add((mutOn(6896) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات على الأداء' : 'Technique notes',
        log.techniqueNotes); }
    if (!mutOn(6897)) { add((mutOn(6898) ? (!(isArabic)) : (isArabic)) ? 'نقاط التحسين' : 'Areas to improve', log.areasToImprove); }
    if (!mutOn(6899)) { add((mutOn(6900) ? (!(isArabic)) : (isArabic)) ? 'تركيز الحصة الجاية' : 'Next session focus',
        log.nextSessionFocus); }
    if (log.clientEffortRating != null) {
      if (!mutOn(6902)) { add((mutOn(6903) ? (!(isArabic)) : (isArabic)) ? 'تقييم المجهود' : 'Effort rating',
          '${log.clientEffortRating}/5'); }
    }

    if ((mutOn(6904) ? (!(entries.isEmpty)) : mutOn(6905) ? (entries.isNotEmpty) : (entries.isEmpty))) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          (mutOn(6906) ? (!(isArabic)) : (isArabic))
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
  bool get _awaitsNumbers => (mutOn(6907) ? (session.status.toLowerCase() == 'completed' || session.exerciseLogs.isEmpty) : ((mutOn(6908) ? (session.status.toLowerCase() != 'completed') : ((mutOn(6909) ? (session.status.toUpperCase()) : (session.status.toLowerCase())) == 'completed')) && (mutOn(6910) ? (session.exerciseLogs.isNotEmpty) : (session.exerciseLogs.isEmpty))));

  String get _locale => (mutOn(6911) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';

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
          Text(DateFormat((mutOn(6912) ? (!(isArabic)) : (isArabic)) ? 'EEEE d MMMM yyyy' : 'EEEE, MMM d, yyyy', _locale).format(at),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
            '${DateFormat('h:mm a', _locale).format(at)} · ${session.durationMinutes} ${(mutOn(6913) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'}',
            style: text.bodySmall?.copyWith(color: context.mutedText),
          ),
          const SizedBox(height: 12),
          if (coach != null) _Fact(icon: Icons.person_outline_rounded, label: (mutOn(6915) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Coach', value: coach!),
          _Fact(
            icon: Icons.fitness_center_rounded,
            label: (mutOn(6916) ? (!(isArabic)) : (isArabic)) ? 'النوع' : 'Type',
            value: sessionTypeLabel(session.sessionType, isArabic),
          ),
          _Fact(
            icon: Icons.task_alt_rounded,
            label: (mutOn(6917) ? (!(isArabic)) : (isArabic)) ? 'الحالة' : 'Status',
            value: sessionStatusLabel(session.status, isArabic),
          ),
          if ((mutOn(6918) ? (!(focus.isNotEmpty)) : mutOn(6919) ? (focus.isEmpty) : (focus.isNotEmpty))) _Fact(icon: Icons.flag_outlined, label: (mutOn(6920) ? (!(isArabic)) : (isArabic)) ? 'التركيز' : 'Focus', value: focus),
          if ((mutOn(6921) ? (!(_awaitsNumbers)) : (_awaitsNumbers))) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('session_no_numbers_note'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.softFill, borderRadius: BorderRadius.circular(14)),
              child: Text(
                (mutOn(6922) ? (!(isArabic)) : (isArabic))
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
