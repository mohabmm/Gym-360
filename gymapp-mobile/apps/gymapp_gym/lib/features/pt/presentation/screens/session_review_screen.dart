import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/desk_refresh.dart';
import '../../../../core/providers.dart';
import '../../../members/presentation/providers/members_provider.dart';
import '../../../trainers/presentation/providers/trainers_provider.dart';
import '../providers/pt_providers.dart';

/// pt.dual_session_logging — sessions the trainee said did not happen. Reversing
/// one gives the session back to the trainee's package.
class SessionReviewScreen extends ConsumerWidget {
  const SessionReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final sessions = ref.watch(disputedSessionsProvider);
    final format = DateFormat('EEE d MMM · HH:mm', isArabic ? 'ar' : 'en');

    Future<void> reverse(SessionModel s) async {
      final messenger = ScaffoldMessenger.of(context);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title:
              Text(isArabic ? 'إلغاء احتساب الحصة؟' : 'Reverse this session?'),
          content: Text(isArabic
              ? 'لن تُحتسب الحصة وستعود إلى باقة المتدرب.'
              : 'The session will no longer count and goes back to the trainee\'s package.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(isArabic ? 'إلغاء' : 'Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(isArabic ? 'تأكيد' : 'Confirm')),
          ],
        ),
      );
      if (ok != true) return;
      try {
        await ref
            .read(apiClientProvider)
            .postVoid(ApiEndpoints.sessionReverse(s.id));
        refreshAfterPackageChange(ref, s.memberId);
        messenger.showSnackBar(SnackBar(
            content: Text(
                isArabic ? 'تمت إعادة الحصة للباقة' : 'Session given back')));
      } catch (_) {
        messenger.showSnackBar(SnackBar(
            content: Text(
                isArabic ? 'تعذّر التنفيذ' : 'Could not reverse the session')));
      }
    }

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
                    onReverse: () => reverse(list[i]),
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
/// only ids), when it was, and the button that gives the session back.
class _DisputedCard extends ConsumerWidget {
  final SessionModel session;
  final bool isArabic;
  final String when;
  final VoidCallback onReverse;

  const _DisputedCard({required this.session, required this.isArabic, required this.when, required this.onReverse});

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
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(onPressed: onReverse, child: Text(isArabic ? 'إلغاء الاحتساب' : 'Reverse')),
          ),
        ],
      ),
    );
  }
}
