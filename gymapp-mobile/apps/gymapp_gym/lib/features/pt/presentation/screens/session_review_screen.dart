import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../members/presentation/providers/members_provider.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../providers/pt_providers.dart';

/// What the desk can decide about a session the trainee said did not happen: the route it
/// calls, the short question asked first, and what the desk is told when it is done.
class _Decision {
  final String Function(String sessionId) route;
  final _Wording title;
  final _Wording body;
  final _Wording done;

  const _Decision({required this.route, required this.title, required this.body, required this.done});

  /// The trainee is right: the session stops counting and goes back to the package.
  static const reverse = _Decision(
    route: ApiEndpoints.sessionReverse,
    title: (ar: 'إلغاء احتساب الحصة؟', en: 'Reverse this session?'),
    body: (
      ar: 'لن تُحتسب الحصة وستعود إلى باقة المتدرب.',
      en: "The session will no longer count and goes back to the trainee's package.",
    ),
    done: (ar: 'تمت إعادة الحصة للباقة', en: 'Session given back'),
  );

  /// The session did happen: it stays counted and only leaves the review list.
  static const happened = _Decision(
    route: sessionDisputeRejectPath,
    title: (ar: 'الحصة حصلت فعلاً؟', en: 'Did the session happen?'),
    body: (
      ar: 'الحصة هتفضل محسوبة من باقة المتدرب، وهتتشال من قايمة المراجعة.',
      en: "The session stays counted on the trainee's package and leaves the review list.",
    ),
    done: (ar: 'تمام، الحصة فضلت محسوبة', en: 'Done. The session stays counted.'),
  );
}

typedef _Wording = ({String ar, String en});

/// The desk decided a disputed session did happen (the server answers 204).
String sessionDisputeRejectPath(String sessionId) =>
    '${ApiEndpoints.basePrefix}/scheduling/sessions/$sessionId/dispute/reject';

/// Why a decision did not go through, in the screen's language. A server that does not
/// have the "session happened" route yet answers 404: say it is not available yet instead
/// of "not found".
String _failureText(Object error, bool isArabic) {
  if (error is ApiException && error.statusCode == 404) {
    return isArabic
        ? 'الاختيار ده لسه مش متاح. جرّب تاني بعد شوية.'
        : 'This option is not available yet. Please try again later.';
  }
  return staffErrorText(error, isArabic: isArabic);
}

/// pt.dual_session_logging — sessions the trainee said did not happen. The desk either
/// reverses one (it goes back to the trainee's package) or says it did happen.
class SessionReviewScreen extends ConsumerWidget {
  const SessionReviewScreen({super.key});

  /// Asks the short question, sends the decision, then reloads every number it changes.
  Future<void> _decide(BuildContext context, WidgetRef ref, SessionModel s, _Decision decision) async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    String say(_Wording w) => isArabic ? w.ar : w.en;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(say(decision.title)),
        content: Text(say(decision.body)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(isArabic ? 'تأكيد' : 'Confirm')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(apiClientProvider).postVoid(decision.route(s.id));
      refreshAfterPackageChange(ref, s.memberId);
      messenger.showSnackBar(SnackBar(content: Text(say(decision.done))));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(_failureText(error, isArabic))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final sessions = ref.watch(disputedSessionsProvider);
    final format = DateFormat('EEE d MMM · HH:mm', isArabic ? 'ar' : 'en');

    return Scaffold(
      appBar:
          AppBar(title: Text(isArabic ? 'حصص للمراجعة' : 'Sessions to review')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => ref.refresh(disputedSessionsProvider.future),
        child: sessions.when(
          data: (list) => list.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 60),
                  EmptyState(
                    icon: Icons.fact_check_outlined,
                    title:
                        isArabic ? 'لا توجد اعتراضات' : 'No disputed sessions',
                    subtitle: isArabic
                        ? 'يظهر هنا ما يعترض عليه المتدرب.'
                        : 'Sessions a trainee disputes show up here.',
                  ),
                ])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _DisputedCard(
                    session: list[i],
                    isArabic: isArabic,
                    when: format.format(list[i].scheduledAt),
                    onReverse: () => _decide(context, ref, list[i], _Decision.reverse),
                    onHappened: () => _decide(context, ref, list[i], _Decision.happened),
                  ),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(
            message: isArabic ? 'تعذر التحميل' : 'Could not load',
            onRetry: () => ref.invalidate(disputedSessionsProvider),
          ),
        ),
      )),
    );
  }
}

/// One disputed session: whose it is and with which coach (looked up by id, the list sends
/// only ids), when it was, and the desk's two answers: it happened, or give it back.
class _DisputedCard extends ConsumerWidget {
  final SessionModel session;
  final bool isArabic;
  final String when;
  final VoidCallback onReverse;
  final VoidCallback onHappened;

  const _DisputedCard({
    required this.session,
    required this.isArabic,
    required this.when,
    required this.onReverse,
    required this.onHappened,
  });

  /// The member's name, looked up by id; a plain "Trainee" until it loads.
  String _memberName(WidgetRef ref) {
    final member = ref.watch(memberDetailProvider(session.memberId)).valueOrNull;
    if (member == null) return isArabic ? 'متدرب' : 'Trainee';
    return '${member.firstName} ${member.lastName}'.trim();
  }

  /// «المدرب: … · الأحد 20 ديسمبر · 19:00»; only the time while the coach is not known.
  String _coachAndTime(WidgetRef ref) {
    final coach = ref.watch(trainersProvider).valueOrNull?.where((t) => t.id == session.trainerId).firstOrNull;
    if (coach == null) return when;
    final name = '${coach.firstName} ${coach.lastName}'.trim();
    return isArabic ? 'المدرب: ${asName(name)} · $when' : 'Coach: $name · $when';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final focus = (session.focus ?? '').trim();
    return AppCard(
      key: ValueKey('disputed-${session.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.report_outlined, color: AppColors.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_memberName(ref), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(_coachAndTime(ref), style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
                if (focus.isNotEmpty) Text(focus, style: theme.textTheme.bodySmall),
              ]),
            ),
          ]),
          // Side by side where they fit; one under the other on a narrow phone or with large text.
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              children: [
                TextButton(onPressed: onHappened, child: Text(isArabic ? 'الحصة حصلت' : 'Session happened')),
                TextButton(onPressed: onReverse, child: Text(isArabic ? 'إلغاء الاحتساب' : 'Reverse')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
