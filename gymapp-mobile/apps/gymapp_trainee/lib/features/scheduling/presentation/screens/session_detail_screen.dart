import 'package:flutter/material.dart';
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
import 'session_feedback_screen.dart';
import '../session_status_l10n.dart';
import '../widgets/pt_session_widgets.dart';
import '../widgets/take_back_objection.dart';
import '../../../../core/last_data.dart';

const _disputed = 'Disputed';
const _reversed = 'Reversed';

extension on SessionDetailModel {
  /// The member said they did not attend it: reception is looking into it, or took it back.
  bool get isObjected => memberConfirmation == _disputed || memberConfirmation == _reversed;

  /// Done, and the member was there as far as anyone says.
  bool get wasTrained => status.toLowerCase() == 'completed' && !isObjected;
}

class SessionDetailScreen extends ConsumerWidget {
  final String sessionId;
  const SessionDetailScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final asyncSession = ref.watch(sessionDetailProvider(sessionId));

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'تفاصيل الحصة' : 'Session details'),
      ),
      body: TabletBody(child: asyncSession.when(
        skipError: ref.watch(keepLastDataProvider),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: ConnectionErrorText.of(e, isArabic: false) ?? "Couldn't load this session",
          messageAr: ConnectionErrorText.of(e, isArabic: true) ?? 'ماقدرناش نحمّل الحصة',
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
    if (!recapOn || !session.wasTrained) return detail;
    return ref.watch(myExerciseProgressProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => detail,
          data: (board) {
            final summary = board.sessions.where((s) => s.sessionId == session.id).firstOrNull;
            if (summary == null) return detail;
            final strings = ExerciseProgressStrings(isArabic);
            final meta = [
              DateFormat(isArabic ? 'EEEE d MMMM · h:mm a' : 'EEE, MMM d · h:mm a', isArabic ? 'ar' : 'en')
                  .format(session.scheduledAt),
              '${session.durationMinutes} ${isArabic ? 'دقيقة' : 'min'}',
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
                  feedback: session.memberLog,
                ),
                if (_hasExtraNotes(session.trainerLog)) ...[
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
      ((log.techniqueNotes?.trim().isNotEmpty ?? false) || (log.areasToImprove?.trim().isNotEmpty ?? false));
}

class _Body extends ConsumerWidget {
  final SessionDetailModel session;
  final bool isArabic;

  const _Body({required this.session, required this.isArabic});

  /// The coach who ran the session: the one on the member's packages, else the membership's
  /// assigned coach. Null when neither names them (the row is then left out).
  String? _trainerName(WidgetRef ref) {
    String? clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
    final packages = ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
    final fromPackage =
        packages.where((p) => p.trainerId == session.trainerId).map((p) => clean(p.trainerName)).whereType<String>().firstOrNull;
    if (fromPackage != null) return fromPackage;
    final memberships = ref.watch(authProvider).valueOrNull?.user?.gymMemberships ?? const <GymMembershipModel>[];
    final fromMembership = memberships
        .where((m) => m.assignedTrainerId == session.trainerId)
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
    final pastWindow = _statusCancellable(session.status) && !canCancel;
    final showProgressLink = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SummaryCard(session: session, coach: _trainerName(ref), isArabic: isArabic),
        if (session.exerciseLogs.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            isArabic ? 'التمارين' : 'Exercises',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...(() {
            final sorted = [...session.exerciseLogs]
              ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
            return sorted
                .map((log) => _ExerciseLogTile(log: log, isArabic: isArabic));
          })(),
          if (showProgressLink)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.exerciseProgress),
                icon: const Icon(TrendIcons.up, size: 18),
                label: Text(isArabic ? 'شاهد تقدمك في كل تمرين' : 'See your progress on every exercise'),
              ),
            ),
        ],
        if (session.wasTrained) ...[
          const SizedBox(height: 16),
          MemberVoiceNoteSection(sessionId: session.id),
        ],
        if (session.trainerLog != null) ...[
          const SizedBox(height: 24),
          Text(
            isArabic ? 'ملاحظات المدرب' : 'Trainer Notes',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _TrainerLogCard(log: session.trainerLog!, isArabic: isArabic),
        ],
        const SizedBox(height: 16),
        if (canCancel)
          OutlinedButton.icon(
            onPressed: () => _cancel(context, ref),
            icon: const Icon(Icons.cancel_outlined),
            label: Text(isArabic ? 'إلغاء الحجز' : 'Cancel booking'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
          ),
        if (pastWindow)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              isArabic
                  ? 'لا يمكن إلغاء الحصة إلا قبل $windowHours ساعة من موعدها'
                  : 'Sessions can only be cancelled at least $windowHours hours before their scheduled time',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (session.wasTrained) ...[
          _SayButton(session: session, isArabic: isArabic),
        ],
      ],
    );
  }

  bool _statusCancellable(String s) {
    final v = s.toLowerCase();
    return v == 'scheduled' || v == 'confirmed' || v == 'pending';
  }

  /// True only when status is cancellable AND we are still outside the gym's
  /// cancellation window. The window comes from the per-gym session policy
  /// (default 24h, configurable by staff).
  bool _canCancelNow(int windowHours) {
    if (!_statusCancellable(session.status)) return false;
    final earliestForbidden =
        session.scheduledAt.subtract(Duration(hours: windowHours));
    return DateTime.now().isBefore(earliestForbidden);
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final cancelled = await cancelBooking(context, ref, session.id);
    if (cancelled && context.mounted) context.pop();
  }
}

class _ExerciseLogTile extends StatelessWidget {
  final SessionExerciseLogModel log;
  final bool isArabic;
  const _ExerciseLogTile({required this.log, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = isArabic && (log.exerciseNameAr?.trim().isNotEmpty ?? false)
        ? log.exerciseNameAr!
        : log.exerciseName;

    // Reps may be "10" or per-set CSV "10,8,8". Render the per-set breakdown
    // when present so trainee sees what trainer actually logged.
    final repsRaw = log.reps.trim();
    final perSet = repsRaw.contains(',')
        ? repsRaw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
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
          if (log.setEntries.isNotEmpty)
            for (final (i, set) in log.setEntries.indexed)
              _SetLine(index: i, set: set, timed: log.measure == 'time', isArabic: isArabic)
          else ...[
            _kv(theme, isArabic ? 'المجموعات' : 'Sets', '${log.sets}'),
            _kv(
              theme,
              isArabic ? 'التكرارات' : 'Reps',
              perSet.isEmpty ? repsRaw : perSet.join(' • '),
            ),
            if (log.weight != null)
              _kv(
                theme,
                isArabic ? 'الوزن' : 'Weight',
                '${_fmtWeight(log.weight!)} ${isArabic ? 'كجم' : 'kg'}',
              ),
          ],
          if (log.notes != null && log.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            _kv(theme, isArabic ? 'ملاحظات' : 'Notes', log.notes!.trim()),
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
      w == w.truncateToDouble() ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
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
    final kg = set.weight == null ? null : '${_ExerciseLogTile._formatWeight(set.weight!)} ${isArabic ? 'كجم' : 'kg'}';
    if (timed) {
      final s = set.seconds ?? 0;
      final time = s < 60 ? '$s${isArabic ? 'ث' : 's'}' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
      return kg == null ? time : '$time + $kg';
    }
    final reps = '${set.reps ?? 0} ${isArabic ? 'عدة' : 'reps'}';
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
            child: Text(isArabic ? 'م${index + 1}' : 'S${index + 1}',
                style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_amount, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                if (set.hasNote)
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
      if (value != null && value.trim().isNotEmpty) {
        entries.add((label, value.trim()));
      }
    }

    add(isArabic ? 'الملاحظات' : 'Feedback', log.feedback);
    add(isArabic ? 'الأداء الفعلي مقابل المخطط' : 'Actual vs planned',
        log.actualVsPlanned);
    add(isArabic ? 'التمارين المنفذة' : 'Exercises performed',
        log.exercisesPerformed);
    add(isArabic ? 'ملاحظات على الأداء' : 'Technique notes',
        log.techniqueNotes);
    add(isArabic ? 'نقاط التحسين' : 'Areas to improve', log.areasToImprove);
    add(isArabic ? 'تركيز الحصة الجاية' : 'Next session focus',
        log.nextSessionFocus);
    if (log.clientEffortRating != null) {
      add(isArabic ? 'تقييم المجهود' : 'Effort rating',
          '${log.clientEffortRating}/5');
    }

    if (entries.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          isArabic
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
  bool get _awaitsNumbers => session.wasTrained && session.exerciseLogs.isEmpty;

  /// What there is to know about this session besides its facts; null when nothing.
  (Key, String)? get _note {
    if (_awaitsNumbers) {
      return (
        const Key('session_no_numbers_note'),
        isArabic
            ? 'أرقام الحصة (التمارين والأوزان) بتظهر هنا لما مدربك يسجّلها.'
            : 'The numbers of this session (exercises and weights) show here once your coach records them.',
      );
    }
    final text = switch (session.memberConfirmation) {
      _disputed => isArabic
          ? 'قلت إنك ماحضرتش الحصة دي. الاستقبال بيراجعها.'
          : 'You said you did not attend this session. Reception is looking into it.',
      _reversed => isArabic
          ? 'الحصة دي اتلغت ورجعت لباقتك.'
          : 'This session was taken back and returned to your package.',
      _ => null,
    };
    return text == null ? null : (const Key('session_objection_note'), text);
  }

  String get _status {
    if (session.isObjected) return confirmationLabel(session.memberConfirmation, isArabic);
    return sessionStatusLabel(session.status, isArabic);
  }

  String get _locale => isArabic ? 'ar' : 'en';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final at = session.scheduledAt;
    final focus = session.focus?.trim() ?? '';
    final note = _note;
    return AppCard(
      key: const Key('session_summary_card'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(DateFormat(isArabic ? 'EEEE d MMMM yyyy' : 'EEEE, MMM d, yyyy', _locale).format(at),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
            '${DateFormat('h:mm a', _locale).format(at)} · ${session.durationMinutes} ${isArabic ? 'دقيقة' : 'min'}',
            style: text.bodySmall?.copyWith(color: context.mutedText),
          ),
          const SizedBox(height: 12),
          if (coach != null) _Fact(icon: Icons.person_outline_rounded, label: isArabic ? 'المدرب' : 'Coach', value: coach!),
          _Fact(
            icon: Icons.fitness_center_rounded,
            label: isArabic ? 'النوع' : 'Type',
            value: sessionTypeLabel(session.sessionType, isArabic),
          ),
          _Fact(
            icon: Icons.task_alt_rounded,
            label: isArabic ? 'الحالة' : 'Status',
            value: _status,
          ),
          if (focus.isNotEmpty) _Fact(icon: Icons.flag_outlined, label: isArabic ? 'التركيز' : 'Focus', value: focus),
          if (note != null) ...[
            const SizedBox(height: 8),
            Container(
              key: note.$1,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.softFill, borderRadius: BorderRadius.circular(14)),
              child: Text(
                note.$2,
                style: text.bodySmall?.copyWith(color: context.mutedText),
              ),
            ),
            if (session.memberConfirmation == _disputed) TakeBackObjection(sessionId: session.id),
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

/// Opens the member's note (and stars, where the gym has them) for a session that was trained.
class _SayButton extends ConsumerWidget {
  final SessionDetailModel session;
  final bool isArabic;

  const _SayButton({required this.session, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratingsOn = ref.watch(coachRatingsOnProvider);
    final said = session.memberLog;
    final done = said.isComplete(ratingsOn: ratingsOn);
    final ask = said.canRate(ratingsOn: ratingsOn)
        ? (isArabic ? 'قيّم مدربك' : 'Rate your coach')
        : (isArabic ? 'اكتب ملاحظة لمدربك' : 'Write your coach a note');
    return FilledButton.icon(
      onPressed: () => context.push(AppRoutes.sessionFeedback.replaceFirst(':sessionId', session.id)),
      icon: const Icon(Icons.rate_review_outlined),
      label: Text(done ? (isArabic ? 'رأيك اللي بعته' : 'What you sent') : ask),
    );
  }
}
