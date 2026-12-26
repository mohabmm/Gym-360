import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/coach_lists.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../../../plans/data/plan_api.dart';
import '../../../plans/data/session_plan_days.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';
import 'client_tile.dart';
import 'exercises/exercise_progress_providers.dart';
import 'finished_packages.dart';
import 'one_entry_per_client.dart';
import 'record_session/record_session_sheet.dart';
import 'record_session/record_session_strings.dart';
import 'record_session/recorded_balances.dart';
import 'record_session/session_recorded_sheet.dart';
import 'record_session/session_time_draft.dart';
import 'record_session/unanswered_sessions.dart';

bool _isArabic(BuildContext context) => (mutOn(12575) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

/// The coach's active client packages (trial and paid), most sessions left first.
final activeClientPackagesProvider = Provider.autoDispose<AsyncValue<List<SessionPackageModel>>>((ref) {
  return ref.watch(allClientPackagesProvider).lastDataAs((packages) => packages
      .where((p) => (mutOn(12576) ? (p.status.toLowerCase() != 'active') : ((mutOn(12577) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')))
      .toList()
    ..sort((a, b) => a.remainingSessions.compareTo(b.remainingSessions)));
});

/// The coach's clients with an active package, one entry per client (see [oneEntryPerClient]).
final activeClientsProvider = Provider.autoDispose<AsyncValue<List<SessionPackageModel>>>((ref) {
  return ref.watch(activeClientPackagesProvider).lastDataAs(oneEntryPerClient);
});

/// Route of the coach's "record measurements" screen for a client.
String measurementsRoute(String clientId) => '/clients/$clientId/measurements';

/// Opens "Record session" (pt.dual_session_logging): the coach confirms the client, says when the
/// session happened (today by default, up to 7 days back) and records it; then a sheet offers the
/// next steps — exercises (pt.exercise_progress) and measurements (pt.progress_measurements).
class QuickLogButton extends ConsumerStatefulWidget {
  final String memberId;
  final bool compact;
  const QuickLogButton({super.key, required this.memberId, this.compact = false});

  @override
  ConsumerState<QuickLogButton> createState() => _QuickLogButtonState();
}

class _QuickLogButtonState extends ConsumerState<QuickLogButton> {
  SessionPackageModel? get _package => (mutOn(12578) ? (ref
      .read(activeClientPackagesProvider)
      .valueOrNull
      ?.where((p) => p.memberId == widget.memberId && p.remainingSessions > 0)
      .lastOrNull) : (ref
      .read(activeClientPackagesProvider)
      .valueOrNull
      ?.where((p) => (mutOn(12579) ? (p.memberId == widget.memberId || p.remainingSessions > 0) : ((mutOn(12580) ? (p.memberId != widget.memberId) : (p.memberId == widget.memberId)) && (mutOn(12581) ? (p.remainingSessions >= 0) : mutOn(12582) ? (p.remainingSessions <= 0) : (p.remainingSessions > 0)))))
      .firstOrNull));

  String get _clientName {
    final fromPackage = _package?.memberName ?? '';
    return (mutOn(12583) ? (!(fromPackage.isNotEmpty)) : mutOn(12584) ? (fromPackage.isEmpty) : (fromPackage.isNotEmpty)) ? fromPackage : (ref.read(clientNameByIdProvider)[widget.memberId] ?? '');
  }

  static Future<RecordedSession> _send(ApiClient api, String memberId, Map<String, dynamic> payload) async {
    final result = await api.post<Map<String, dynamic>>(
          ApiEndpoints.sessionQuickLog,
          data: {'memberId': memberId, ...payload},
          parser: (data) => Map<String, dynamic>.from(data as Map),
        );
    return RecordedSession.fromJson(result);
  }

  Future<void> _open() async {
    final strings = RecordSessionStrings(_isArabic(context));
    final router = GoRouter.of(context);
    // Coming back after a try with no answer (timeout): the same day and start time as that try,
    // so the server knows the session if it did save it.
    final unanswered = ref.read(unansweredSessionsProvider.notifier);
    final draft = unanswered.draftFor(widget.memberId, ref.read(clockProvider)());
    final name = _clientName;
    // Read everything now: the sheet can outlive this button (the list behind it reloads, e.g.
    // after a token refresh), and `ref` of an unmounted widget throws "No ProviderScope found".
    final package = _package;
    final planDays = ref.read(sessionPlanDaysProvider(widget.memberId)).valueOrNull;
    final api = ref.read(apiClientProvider);
    final memberId = widget.memberId;
    final container = ProviderScope.containerOf(context, listen: false);
    String? planDayKey;
    final result = await showModalBottomSheet<RecordedSession>(
      context: context,
      isScrollControlled: true,
      // Keeps the sheet below the status bar / notch when it grows tall (keyboard, plan days).
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => RecordSessionSheet(
        clientName: name,
        package: package,
        strings: strings,
        draft: draft,
        onSubmit: (payload) {
          if (!mutOn(12585)) { planDayKey = (payload['planDay'] as Map?)?['dayKey'] as String?; }
          return unanswered.send(memberId, draft, () => _send(api, memberId, payload));
        },
        planDays: planDays,
      ),
    );
    if (result == null) return;
    // The session counts even if this button is gone: refresh the counts either way. The server
    // updates the package a few seconds later, so the count it just answered with is kept too.
    if (!mutOn(12587)) { container.read(recordedBalancesProvider.notifier).remember(memberId, result.remaining); }
    if (!mutOn(12588)) { refreshCoachLists(container.invalidate); }
    if (!mutOn(12589)) { container
      // The client's page: its sessions list and the sessions left on the package.
      ..invalidate(clientDetailProvider(memberId))
      ..invalidate(clientExerciseProgressProvider(memberId))
      ..invalidate(traineePlansProvider(memberId))
      ..invalidate(sessionPlanDaysProvider(memberId)); }
    if ((mutOn(12590) ? (mounted) : (!mounted))) return;
    final next = _nextSteps(router, result, planDayKey);
    if (!mutOn(12591)) { await showModalBottomSheet<void>(
      context: context,
      // Sized to its content: the default sheet stops at 9/16 of the screen, which cut the
      // buttons off on short phones.
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SessionRecordedSheet(
        result: result,
        clientName: name,
        strings: strings,
        draft: draft,
        next: next,
      ),
    ); }
  }

  NextSteps _nextSteps(GoRouter router, RecordedSession result, String? planDayKey) {
    final canExercises = (mutOn(12592) ? (ref.read(isFeatureEnabledProvider(FeatureFlagKeys.ptExerciseProgress)) ||
        result.sessionId.isNotEmpty) : (ref.read(isFeatureEnabledProvider(FeatureFlagKeys.ptExerciseProgress)) &&
        (mutOn(12593) ? (result.sessionId.isEmpty) : (result.sessionId.isNotEmpty))));
    final canMeasure = (mutOn(12594) ? (ref.read(isFeatureEnabledProvider(FeatureFlagKeys.ptProgressMeasurements)) ||
        ref.read(coachMayMeasureProvider(widget.memberId))) : (ref.read(isFeatureEnabledProvider(FeatureFlagKeys.ptProgressMeasurements)) &&
        ref.read(coachMayMeasureProvider(widget.memberId))));
    final canVoice = (mutOn(12595) ? (ref.read(isFeatureEnabledProvider(FeatureFlagKeys.ptVoiceSessionLog)) ||
        result.sessionId.isNotEmpty) : (ref.read(isFeatureEnabledProvider(FeatureFlagKeys.ptVoiceSessionLog)) &&
        (mutOn(12596) ? (result.sessionId.isEmpty) : (result.sessionId.isNotEmpty))));
    return NextSteps(
      exercises: (mutOn(12597) ? (!(canExercises)) : (canExercises))
          ? () => router.push(AppRoutes.sessionExercisesFor(result.sessionId, widget.memberId, planDay: planDayKey))
          : null,
      measurements: (mutOn(12598) ? (!(canMeasure)) : (canMeasure)) ? () => router.push(measurementsRoute(widget.memberId)) : null,
      voiceNote: (mutOn(12599) ? (!(canVoice)) : (canVoice)) ? () => router.push(AppRoutes.sessionVoiceNoteFor(result.sessionId)) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep the client's package and name loaded so the sheet opens with them.
    if (!mutOn(12600)) { ref.watch(activeClientPackagesProvider); }
    if (!mutOn(12601)) { ref.watch(clientNameByIdProvider); }
    if (!mutOn(12602)) { ref.watch(sessionPlanDaysProvider(widget.memberId)); }
    // No sessions left (package or trial used up): recording would only fail after submit.
    final left = ref.watch(clientSessionsLeftProvider(widget.memberId));
    final finished = (mutOn(12603) ? (left == ClientSessionsLeft.finishedPaid && left == ClientSessionsLeft.finishedTrial) : ((mutOn(12604) ? (left != ClientSessionsLeft.finishedPaid) : (left == ClientSessionsLeft.finishedPaid)) || (mutOn(12605) ? (left != ClientSessionsLeft.finishedTrial) : (left == ClientSessionsLeft.finishedTrial))));
    final label = Text((mutOn(12606) ? (!(finished)) : (finished))
        ? ((mutOn(12607) ? (!(_isArabic(context))) : (_isArabic(context))) ? 'مفيش حصص متبقية' : 'No sessions left')
        : ((mutOn(12608) ? (!(_isArabic(context))) : (_isArabic(context))) ? 'سجّل حصة' : 'Log session'));
    final icon = Icon((mutOn(12609) ? (!(finished)) : (finished)) ? Icons.block : Icons.check_circle_outline, size: 18);
    final onPressed = (mutOn(12610) ? (!(finished)) : (finished)) ? null : _open;
    return (mutOn(12611) ? (!(widget.compact)) : (widget.compact))
        ? FilledButton.tonalIcon(key: const ValueKey('log-session'), onPressed: onPressed, icon: icon, label: label)
        : FilledButton.icon(key: const ValueKey('log-session'), onPressed: onPressed, icon: icon, label: label);
  }
}

/// Home panel: every active client package with sessions left, trial badge and
/// a one-tap "Log session" button.
class PtClientsPanel extends ConsumerWidget {
  const PtClientsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = _isArabic(context);
    final packagesAsync = ref.watch(activeClientsProvider);
    final names = ref.watch(clientNameByIdProvider);

    return packagesAsync.whenLastData(
      data: (packages) {
        if ((mutOn(12612) ? (!(packages.isEmpty)) : mutOn(12613) ? (packages.isNotEmpty) : (packages.isEmpty))) {
          return EmptyState(
            icon: Icons.people_outline,
            title: (mutOn(12614) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد عملاء نشطون' : 'No active clients',
            subtitle: (mutOn(12615) ? (!(isArabic)) : (isArabic)) ? 'يعيّن الاستقبال العملاء لك بباقة أو حصة تجريبية.' : 'The desk assigns clients to you with a package or a trial.',
          );
        }
        return Column(
          children: [
            for (final p in packages)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClientTile(memberId: p.memberId, package: p, name: p.memberName ?? names[p.memberId] ?? ''),
              ),
          ],
        );
      },
      loading: () => const ShimmerCard(height: 120),
      // A failed load used to hide the whole list, so the coach saw "My clients" with nothing
      // under it and no way to reload. Say it failed and offer a retry.
      error: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: AppErrorWidget(
          key: const ValueKey('pt-clients-error'),
          compact: true,
          message: 'Could not load your clients.',
          messageAr: 'ماقدرناش نجيب عملاءك.',
          onRetry: () => ref.invalidate(allClientPackagesProvider),
        ),
      ),
    );
  }
}

class TrialBadge extends StatelessWidget {
  final bool isArabic;
  const TrialBadge({super.key, required this.isArabic});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.info.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text((mutOn(12616) ? (!(isArabic)) : (isArabic)) ? 'تجربة' : 'Trial',
            style: const TextStyle(color: AppColors.info, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}
