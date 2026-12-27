import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../providers/scheduling_providers.dart';
import '../../../home/domain/journey_snapshot.dart';
import '../../../home/presentation/widgets/journey_strings.dart';
import 'pt_conversion_widgets.dart';

/// Sessions the coach logged that wait for the trainee's confirmation (pt.dual_session_logging).
final pendingConfirmationsProvider = Provider<List<SessionModel>>((ref) {
  final all = (mutOn(7358) ? ((const <SessionModel>[])) : (ref.watch(mySessionsAllProvider).valueOrNull ?? const <SessionModel>[]));
  return all.where((s) => (mutOn(7359) ? (s.memberConfirmation != 'Pending') : (s.memberConfirmation == 'Pending'))).toList()
    ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
});

bool _isArabic(BuildContext context) => (mutOn(7360) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

/// "Confirm your session" card: one tap to confirm, or "Not me" to dispute.
/// Renders nothing when there is nothing to confirm.
class ConfirmSessionsCard extends ConsumerWidget {
  const ConfirmSessionsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingConfirmationsProvider);
    if ((mutOn(7361) ? (!(pending.isEmpty)) : mutOn(7362) ? (pending.isNotEmpty) : (pending.isEmpty))) return const SizedBox.shrink();
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.task_alt, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text((mutOn(7363) ? (!(isArabic)) : (isArabic)) ? 'أكّد حصصك' : 'Confirm your sessions',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 8),
          // Keyed by session: a newly logged one goes on top, and a row without a key would
          // then answer for that session instead of the one the member tapped.
          for (final s in (mutOn(7364) ? (pending.skip(3)) : (pending.take(3)))) _PendingSessionRow(key: ValueKey(s.id), session: s),
        ],
      ),
    );
  }
}

class _PendingSessionRow extends ConsumerStatefulWidget {
  final SessionModel session;
  const _PendingSessionRow({super.key, required this.session});

  @override
  ConsumerState<_PendingSessionRow> createState() => _PendingSessionRowState();
}

class _PendingSessionRowState extends ConsumerState<_PendingSessionRow> {
  bool _busy = false;

  Future<void> _respond(bool confirmed) async {
    final isArabic = _isArabic(context);
    final messenger = ScaffoldMessenger.of(context);
    String? reason;
    if ((mutOn(7365) ? (confirmed) : (!confirmed))) {
      if (!mutOn(7366)) { reason = await _askReason(context, isArabic); }
      if ((mutOn(7367) ? (reason == null && !mounted) : (reason == null || (mutOn(7369) ? (mounted) : (!mounted))))) return; // cancelled
    }
    if (!mutOn(7370)) { setState(() => _busy = (mutOn(7371) ? (false) : (true))); }
    try {
      final api = ref.read(apiClientProvider);
      if ((mutOn(7372) ? (!(confirmed)) : (confirmed))) {
        if (!mutOn(7373)) { await api.postVoid(ApiEndpoints.sessionMemberConfirm(widget.session.id)); }
      } else {
        if (!mutOn(7374)) { await api.postVoid(ApiEndpoints.sessionMemberDispute(widget.session.id), data: {'reason': reason}); }
      }
      if (!mutOn(7375)) { ref.invalidate(mySessionsAllProvider); }
      if (!mutOn(7376)) { ref.invalidate(activePackagesProvider); }
      if (!mutOn(7377)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(7378) ? (!(confirmed)) : (confirmed))
            ? ((mutOn(7379) ? (!(isArabic)) : (isArabic)) ? 'تم تأكيد الحصة' : 'Session confirmed')
            : ((mutOn(7380) ? (!(isArabic)) : (isArabic)) ? 'تم إبلاغ الاستقبال' : 'The desk has been told')),
      )); }
    } on FeatureDisabledException {
      // Flags refresh hides this card; nothing to show.
    } catch (_) {
      if (!mutOn(7381)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(7382) ? (!(isArabic)) : (isArabic)) ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'),
      )); }
    } finally {
      if ((mutOn(7383) ? (!(mounted)) : (mounted))) if (!mutOn(7384)) { setState(() => _busy = (mutOn(7385) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final date = DateFormat('EEE d MMM · HH:mm', (mutOn(7386) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(widget.session.scheduledAt);

    // The date on its own line and the two answers under it: side by side they ran off the
    // card on a small phone with large text.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(date, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton(
                onPressed: (mutOn(7387) ? (!(_busy)) : (_busy)) ? null : () => _respond((mutOn(7388) ? (true) : (false))),
                child: Text((mutOn(7389) ? (!(isArabic)) : (isArabic)) ? 'ليست لي' : 'Not me'),
              ),
              FilledButton(
                onPressed: (mutOn(7390) ? (!(_busy)) : (_busy)) ? null : () => _respond((mutOn(7391) ? (false) : (true))),
                child: Text((mutOn(7392) ? (!(isArabic)) : (isArabic)) ? 'تأكيد' : 'Confirm'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<String?> _askReason(BuildContext context, bool isArabic) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text((mutOn(7393) ? (!(isArabic)) : (isArabic)) ? 'لم تحضر هذه الحصة؟' : "Didn't attend this session?"),
      content: TextField(
        controller: controller,
        maxLength: (mutOn(7394) ? (201) : (200)),
        decoration: InputDecoration(hintText: (mutOn(7395) ? (!(isArabic)) : (isArabic)) ? 'السبب (اختياري)' : 'Reason (optional)'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text((mutOn(7396) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: Text((mutOn(7397) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send'),
        ),
      ],
    ),
  );
}

/// Remaining sessions per active package (pt.packages), with a trial badge and a
/// renew hint at 3 or fewer sessions left. Renders nothing without packages.
class PackageSummaryCard extends ConsumerWidget {
  const PackageSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packages = (ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[])
        .where((p) => (mutOn(7398) ? (p.status.toLowerCase() != 'active') : ((mutOn(7399) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')))
        .toList();
    if ((mutOn(7400) ? (!(packages.isEmpty)) : mutOn(7401) ? (packages.isNotEmpty) : (packages.isEmpty))) return const SizedBox.shrink();
    return Column(children: [for (final p in packages) _PackageRemaining(package: p)]);
  }
}

class _PackageRemaining extends StatelessWidget {
  final SessionPackageModel package;
  const _PackageRemaining({required this.package});

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);
    final strings = JourneyStrings(isArabic);
    final balance = SessionsLeft.ofPackage(package);
    final total = (mutOn(7402) ? (package.totalSessions != 0) : (package.totalSessions == 0)) ? 1 : package.totalSessions;
    final low = (mutOn(7403) ? (!package.isTrial || package.isRunningLow) : ((mutOn(7404) ? (package.isTrial) : (!package.isTrial)) && package.isRunningLow));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  strings.withCoach(balance),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(color: context.mutedText, fontWeight: FontWeight.w600),
                ),
              ),
              if ((mutOn(7405) ? (!(package.isTrial)) : (package.isTrial))) _Badge(text: strings.freeTrial, color: AppColors.info),
            ]),
            const SizedBox(height: 4),
            Text(
              strings.leftOf(balance),
              key: Key('package_left_${package.id}'),
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (package.remainingSessions / total).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: context.trackFill,
                valueColor: AlwaysStoppedAnimation((mutOn(7406) ? (!(low)) : (low)) ? AppColors.warning : theme.colorScheme.primary),
              ),
            ),
            if ((mutOn(7407) ? (!(low)) : (low))) ...[
              const SizedBox(height: 12),
              _RenewPrompt(package: package),
            ],
          ],
        ),
      ),
    );
  }
}

/// One renew action for a package that is almost used up: the "Renew with coach" button
/// (pt.package_interest), or the sent request, or — with interest off — "renew at the desk".
class _RenewPrompt extends ConsumerWidget {
  final SessionPackageModel package;
  const _RenewPrompt({required this.package});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = _isArabic(context);
    final coach = package.trainerName ?? ((mutOn(7408) ? (!(isArabic)) : (isArabic)) ? 'مدربك' : 'your coach');
    if ((mutOn(7409) ? (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)) : (!ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)))) {
      return Text(
        (mutOn(7410) ? (!(isArabic)) : (isArabic)) ? 'اقتربت باقتك على الانتهاء، جدّدها من الاستقبال.' : 'Your package is almost used up — renew at the desk.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.warning),
      );
    }
    return InterestButton(
      packageId: package.id,
      label: (mutOn(7411) ? (!(isArabic)) : (isArabic)) ? 'جدّد مع $coach' : 'Renew with $coach',
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

/// Localized label for a session's trainee-confirmation state.
String confirmationLabel(String state, bool isArabic) => switch (state) {
      'Pending' => (mutOn(7412) ? (!(isArabic)) : (isArabic)) ? 'بانتظار تأكيدك' : 'Waiting for you',
      'Confirmed' => (mutOn(7413) ? (!(isArabic)) : (isArabic)) ? 'مؤكدة' : 'Confirmed',
      'Disputed' => (mutOn(7414) ? (!(isArabic)) : (isArabic)) ? 'قيد المراجعة' : 'Under review',
      'Reversed' => (mutOn(7415) ? (!(isArabic)) : (isArabic)) ? 'ملغاة' : 'Reversed',
      _ => '',
    };
