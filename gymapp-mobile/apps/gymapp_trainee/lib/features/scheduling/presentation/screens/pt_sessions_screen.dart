import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../membership/presentation/providers/membership_providers.dart';
import '../../../progress/presentation/providers/exercise_progress_providers.dart';
import '../../domain/session_glance.dart';
import '../providers/scheduling_providers.dart';
import '../widgets/pt_session_widgets.dart';
import '../widgets/pt_conversion_widgets.dart';
import '../widgets/session_history_card.dart';
import '../../../../core/last_data.dart';
import '../../../../core/reloads.dart';

/// What the session cards read besides the sessions themselves: the coach's exercise board
/// (one request for the whole list, shared with home) and the packages, for the coach's name.
final sessionsBookProvider = Provider.autoDispose<SessionsBook>((ref) {
  final boardOn = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress);
  return SessionsBook(
    board: (mutOn(6716) ? (!(boardOn)) : (boardOn)) ? ref.watch(myExerciseProgressProvider).valueOrNull : null,
    packages: (mutOn(6717) ? ((const <SessionPackageModel>[])) : (ref.watch(allPackagesProvider).valueOrNull ?? const <SessionPackageModel>[])),
    fallbackCoach: ref.watch(myCoachNameProvider),
  );
});

/// "My sessions" for PT gyms (no self-booking): remaining sessions per package,
/// sessions to confirm, and the history of logged sessions.
class PtSessionsScreen extends ConsumerWidget {
  const PtSessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(6718) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final sessionsAsync = ref.watch(mySessionsAllProvider);
    final pagePad = context.responsivePagePadding;

    return Scaffold(
      appBar: AppBar(title: Text((mutOn(6719) ? (!(isArabic)) : (isArabic)) ? 'حصصي' : 'My sessions')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () {
          if (!mutOn(6720)) { ref.invalidate(activePackagesProvider); }
          if (!mutOn(6721)) { ref.invalidate(allPackagesProvider); }
          if (!mutOn(6722)) { ref.invalidate(myPackageInterestProvider); }
          if (!mutOn(6723)) { ref.invalidate(myExerciseProgressProvider); }
          return reloadOrSay(context, [ref.refresh(mySessionsAllProvider.future)]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(pagePad, 12, pagePad, 24),
          children: [
            const FeatureFlagGate(flag: FeatureFlagKeys.ptPackages, child: PackageSummaryCard()),
            const ConfirmSessionsCard(),
            const SizedBox(height: 12),
            ...sessionsAsync.when(
              skipError: ref.watch(keepLastDataProvider),
              data: (sessions) => [_History(sessions: sessions)],
              loading: () => const [_HistoryLoading()],
              error: (_, __) => [
                AppErrorWidget(
                  message: (mutOn(6724) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل الحصص.' : 'Could not load sessions.',
                  onRetry: () => ref.invalidate(mySessionsAllProvider),
                ),
              ],
            ),
          ],
        ),
      )),
    );
  }
}

/// The logged sessions, newest first, under a title that says how many the member has had.
/// A screenful at a time: "Show older sessions" brings the next ones, so none is out of reach.
class _History extends ConsumerStatefulWidget {
  final List<SessionModel> sessions;

  const _History({required this.sessions});

  @override
  ConsumerState<_History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<_History> {
  static const _step = 30;
  int _shown = _step;

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(6725) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final strings = SessionCardStrings(isArabic);
    final logged = SessionsBook.logged(widget.sessions);
    if ((mutOn(6726) ? (!(logged.isEmpty)) : mutOn(6727) ? (logged.isNotEmpty) : (logged.isEmpty))) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: (mutOn(6728) ? (!(isArabic)) : (isArabic)) ? 'لا توجد حصص بعد' : 'No sessions yet',
        subtitle: (mutOn(6729) ? (!(isArabic)) : (isArabic)) ? 'سيظهر هنا كل ما يسجله مدربك من حصص.' : 'Every session your coach logs shows up here.',
      );
    }
    final book = ref.watch(sessionsBookProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HistoryTitle(title: strings.listTitle, count: strings.count(SessionsBook.attended(widget.sessions))),
        const SizedBox(height: 10),
        for (final s in (mutOn(6730) ? (logged.skip(_shown)) : (logged.take(_shown))))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SessionHistoryCard(
              glance: book.glance(s),
              // A confirmed session is the normal case: only the other states get a chip.
              status: (mutOn(6731) ? (s.memberConfirmation != 'Confirmed') : (s.memberConfirmation == 'Confirmed')) ? '' : confirmationLabel(s.memberConfirmation, isArabic),
              onTap: () => context.push('/schedule/sessions/${s.id}'),
            ),
          ),
        if ((mutOn(6732) ? (logged.length >= _shown) : mutOn(6733) ? (logged.length <= _shown) : (logged.length > _shown)))
          TextButton.icon(
            key: const Key('sessions_show_older'),
            onPressed: () => setState(() => (mutOn(6734) ? (_shown -= _step) : (_shown += _step))),
            icon: const Icon(Icons.expand_more_rounded),
            label: Text((mutOn(6735) ? (!(isArabic)) : (isArabic)) ? 'اعرض حصص أقدم' : 'Show older sessions'),
          ),
      ],
    );
  }
}

class _HistoryTitle extends StatelessWidget {
  final String title;
  final String count;

  const _HistoryTitle({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ),
        FactChip(key: const Key('sessions_count'), text: count, color: Theme.of(context).colorScheme.primary),
      ],
    );
  }
}

/// Placeholders in the shape of the session cards while the list loads.
class _HistoryLoading extends StatelessWidget {
  const _HistoryLoading();

  @override
  Widget build(BuildContext context) {
    return const Column(
      key: Key('sessions_loading'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LoadingShimmer(width: 140, height: 20, borderRadius: 8),
        SizedBox(height: 12),
        LoadingShimmer(height: 86, borderRadius: 20),
        SizedBox(height: 10),
        LoadingShimmer(height: 86, borderRadius: 20),
        SizedBox(height: 10),
        LoadingShimmer(height: 86, borderRadius: 20),
      ],
    );
  }
}
