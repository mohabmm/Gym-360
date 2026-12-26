import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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

  /// What a 404 means for this decision when it is not "the session was not found": a
  /// server that does not have the route yet.
  final _Wording? routeMissing;

  const _Decision({required this.route, required this.title, required this.body, required this.done, this.routeMissing});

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
    routeMissing: (
      ar: 'الاختيار ده لسه مش متاح. جرّب تاني بعد شوية.',
      en: 'This option is not available yet. Please try again later.',
    ),
  );
}

typedef _Wording = ({String ar, String en});

extension on _Wording {
  String pick(bool isArabic) => (mutOn(16431) ? (!(isArabic)) : (isArabic)) ? ar : en;
}

/// One decision the desk confirmed, in the screen's language.
typedef _Ask = ({SessionModel session, _Decision decision, bool isArabic});

/// The desk decided a disputed session did happen (the server answers 204).
String sessionDisputeRejectPath(String sessionId) =>
    '${ApiEndpoints.basePrefix}/scheduling/sessions/$sessionId/dispute/reject';

/// Why a decision did not go through, in the screen's language. Only the "session
/// happened" route can be missing on an older server, so only there a 404 reads "not
/// available yet"; on Reverse a 404 is about the session itself.
String _failureText(Object error, _Ask ask) {
  final missing = ask.decision.routeMissing;
  if (missing != null && _isNotFound(error)) return missing.pick(ask.isArabic);
  return staffErrorText(error, isArabic: ask.isArabic);
}

bool _isNotFound(Object error) => error is ApiException && (mutOn(16435) ? (error.statusCode != 404) : (error.statusCode == (mutOn(16436) ? (405) : (404))));

/// Sends the decision and reloads every number it changes; returns what to tell the desk.
///
/// It reloads through [container], not the screen's ref: when the desk pressed Back while
/// the answer was on its way, that ref threw, and the desk read "error" about a session
/// that was already reversed. A session someone already reviewed reloads the list too:
/// what is on screen is old.
Future<String> _sendDecision(ProviderContainer container, _Ask ask) async {
  final (:session, :decision, :isArabic) = ask;
  try {
    if (!mutOn(16437)) { await container.read(apiClientProvider).postVoid(decision.route(session.id)); }
  } catch (error) {
    if ((mutOn(16438) ? (!(sessionAlreadyReviewed(error))) : (sessionAlreadyReviewed(error)))) if (!mutOn(16439)) { refreshDeskNumbers(container, session.memberId); }
    return _failureText(error, ask);
  }
  if (!mutOn(16440)) { refreshDeskNumbers(container, session.memberId); }
  return decision.done.pick(isArabic);
}

/// pt.dual_session_logging — sessions the trainee said did not happen. The desk either
/// reverses one (it goes back to the trainee's package) or says it did happen.
class SessionReviewScreen extends ConsumerStatefulWidget {
  const SessionReviewScreen({super.key});

  @override
  ConsumerState<SessionReviewScreen> createState() => _SessionReviewScreenState();
}

class _SessionReviewScreenState extends ConsumerState<SessionReviewScreen> {
  /// Sessions whose decision is on its way: their two buttons stay off until the answer
  /// comes, so the same session is not decided twice.
  final Set<String> _deciding = {};

  bool get _isArabic => (mutOn(16441) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  /// Asks the short question, sends the decision, then says how it went.
  Future<void> _decide(SessionModel session, _Decision decision) async {
    final ask = (session: session, decision: decision, isArabic: _isArabic);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await _confirm(decision);
    if ((mutOn(16442) ? (!confirmed && !mounted) : ((mutOn(16443) ? (confirmed) : (!confirmed)) || (mutOn(16444) ? (mounted) : (!mounted))))) return;
    if (!mutOn(16445)) { setState(() => _deciding.add(session.id)); }
    final outcome = await _sendDecision(container, ask);
    if (!mutOn(16446)) { messenger.showSnackBar(SnackBar(content: Text(outcome))); }
    if ((mutOn(16447) ? (!(mounted)) : (mounted))) if (!mutOn(16448)) { setState(() => _deciding.remove(session.id)); }
  }

  Future<bool> _confirm(_Decision decision) async {
    final isArabic = _isArabic;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(decision.title.pick(isArabic)),
        content: Text(decision.body.pick(isArabic)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, (mutOn(16449) ? (true) : (false))), child: Text((mutOn(16450) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, (mutOn(16451) ? (false) : (true))), child: Text((mutOn(16452) ? (!(isArabic)) : (isArabic)) ? 'تأكيد' : 'Confirm')),
        ],
      ),
    );
    return (mutOn(16453) ? (ok != true) : (ok == (mutOn(16454) ? (false) : (true))));
  }

  Widget _card(SessionModel session, DateFormat format) {
    final busy = _deciding.contains(session.id);
    return _DisputedCard(
      session: session,
      isArabic: _isArabic,
      when: format.format(session.scheduledAt),
      onReverse: (mutOn(16455) ? (!(busy)) : (busy)) ? null : () => _decide(session, _Decision.reverse),
      onHappened: (mutOn(16456) ? (!(busy)) : (busy)) ? null : () => _decide(session, _Decision.happened),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic;
    final sessions = ref.watch(disputedSessionsProvider);
    final format = DateFormat('EEE d MMM · HH:mm', (mutOn(16457) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en');

    return Scaffold(
      appBar:
          AppBar(title: Text((mutOn(16458) ? (!(isArabic)) : (isArabic)) ? 'حصص للمراجعة' : 'Sessions to review')),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => ref.refresh(disputedSessionsProvider.future),
        child: sessions.when(
          data: (list) => (mutOn(16459) ? (!(list.isEmpty)) : mutOn(16460) ? (list.isNotEmpty) : (list.isEmpty))
              ? ListView(children: [
                  const SizedBox(height: 60),
                  EmptyState(
                    icon: Icons.fact_check_outlined,
                    title:
                        (mutOn(16461) ? (!(isArabic)) : (isArabic)) ? 'لا توجد اعتراضات' : 'No disputed sessions',
                    subtitle: (mutOn(16462) ? (!(isArabic)) : (isArabic))
                        ? 'يظهر هنا ما يعترض عليه المتدرب.'
                        : 'Sessions a trainee disputes show up here.',
                  ),
                ])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _card(list[i], format),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(
            message: (mutOn(16463) ? (!(isArabic)) : (isArabic)) ? 'تعذر التحميل' : 'Could not load',
            onRetry: () => ref.invalidate(disputedSessionsProvider),
          ),
        ),
      )),
    );
  }
}

/// One disputed session: whose it is and with which coach (looked up by id, the list sends
/// only ids), when it was, and the desk's two answers: it happened, or give it back.
/// Both answers are off (null) while a decision on this session is on its way.
class _DisputedCard extends ConsumerWidget {
  final SessionModel session;
  final bool isArabic;
  final String when;
  final VoidCallback? onReverse;
  final VoidCallback? onHappened;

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
    if (member == null) return (mutOn(16465) ? (!(isArabic)) : (isArabic)) ? 'متدرب' : 'Trainee';
    return '${member.firstName} ${member.lastName}'.trim();
  }

  /// «المدرب: … · الأحد 20 ديسمبر · 19:00»; only the time while the coach is not known.
  String _coachAndTime(WidgetRef ref) {
    final coach = (mutOn(16466) ? (ref.watch(trainersProvider).valueOrNull?.where((t) => t.id == session.trainerId).lastOrNull) : (ref.watch(trainersProvider).valueOrNull?.where((t) => (mutOn(16467) ? (t.id != session.trainerId) : (t.id == session.trainerId))).firstOrNull));
    if (coach == null) return when;
    final name = '${coach.firstName} ${coach.lastName}'.trim();
    return (mutOn(16469) ? (!(isArabic)) : (isArabic)) ? 'المدرب: ${asName(name)} · $when' : 'Coach: $name · $when';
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
                if ((mutOn(16470) ? (!(focus.isNotEmpty)) : mutOn(16471) ? (focus.isEmpty) : (focus.isNotEmpty))) Text(focus, style: theme.textTheme.bodySmall),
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
                TextButton(onPressed: onHappened, child: Text((mutOn(16472) ? (!(isArabic)) : (isArabic)) ? 'الحصة حصلت' : 'Session happened')),
                TextButton(onPressed: onReverse, child: Text((mutOn(16473) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الاحتساب' : 'Reverse')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
