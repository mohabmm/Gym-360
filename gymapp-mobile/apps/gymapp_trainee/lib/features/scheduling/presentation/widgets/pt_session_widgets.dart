import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/load_failed.dart';
import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../providers/scheduling_providers.dart';
import '../../../home/domain/journey_snapshot.dart';
import '../../../home/presentation/widgets/journey_strings.dart';
import 'pt_conversion_widgets.dart';

/// Sessions the coach logged that wait for the trainee's confirmation (pt.dual_session_logging).
final pendingConfirmationsProvider = Provider.autoDispose<List<SessionModel>>((ref) {
  final all = ref.watch(mySessionsAllProvider).valueOrNull ?? const <SessionModel>[];
  return all.where((s) => s.memberConfirmation == 'Pending').toList()
    ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
});

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';

/// "Confirm your session" card: one tap to confirm, or "I was not there" to dispute.
/// Renders nothing when there is nothing to confirm.
class ConfirmSessionsCard extends ConsumerWidget {
  const ConfirmSessionsCard({super.key});

  static const _shownAtOnce = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingConfirmationsProvider);
    if (pending.isEmpty) return const SizedBox.shrink();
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
              child: Text(isArabic ? 'أكّد حصصك' : 'Confirm your sessions',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 8),
          // Keyed by session: a newly logged one goes on top, and a row without a key would
          // then answer for that session instead of the one the member tapped.
          for (final s in pending.take(_shownAtOnce)) _PendingSessionRow(key: ValueKey(s.id), session: s),
          if (pending.length > _shownAtOnce)
            Text(
              isArabic
                  ? 'وبعدهم ${sessionsAr(pending.length - _shownAtOnce)} كمان'
                  : 'and ${pending.length - _shownAtOnce} more after these',
              style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText),
            ),
        ],
      ),
    );
  }
}

/// The sessions and what is left of the packages, on every screen that shows them.
void readSessionsAgain(ProviderContainer app) => app
  ..invalidate(mySessionsAllProvider)
  ..invalidate(sessionDetailProvider)
  ..invalidate(activePackagesProvider)
  ..invalidate(allPackagesProvider);

/// Why the member's answer about a session was not taken. One answered meanwhile (the desk took it
/// back, or the member's other phone) cannot be answered again: asking for another try kept it on
/// the card for good.
String answerNotTaken(Object error, bool isArabic, ProviderContainer app) {
  if (error is ApiException && error.errorCode == 'Scheduling.MemberConfirmationNotPending') {
    readSessionsAgain(app);
    return isArabic ? 'الحصة دي اترد عليها قبل كده' : 'This session was already answered';
  }
  final noWay = ConnectionErrorText.of(error, isArabic: isArabic);
  if (noWay != null) return noWay;
  return isArabic ? 'ماقدرناش نبعت ردك. جرّب تاني.' : 'Could not send, please try again';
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
    final app = appOf(context);
    String? reason;
    if (!confirmed) {
      reason = await _askReason(context, isArabic);
      if (reason == null || !mounted) return; // cancelled
    }
    setState(() => _busy = true);
    try {
      final api = ref.read(apiClientProvider);
      if (confirmed) {
        await api.postVoid(ApiEndpoints.sessionMemberConfirm(widget.session.id));
      } else {
        await api.postVoid(ApiEndpoints.sessionMemberDispute(widget.session.id), data: {'reason': reason});
      }
      readSessionsAgain(app);
      messenger.showSnackBar(SnackBar(
        content: Text(confirmed
            ? (isArabic ? 'تم تأكيد الحصة' : 'Session confirmed')
            : (isArabic ? 'تم إبلاغ الاستقبال' : 'The desk has been told')),
      ));
    } on FeatureDisabledException {
      // Flags refresh hides this card; nothing to show.
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(answerNotTaken(e, isArabic, app))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final date = DateFormat('EEE d MMM · h:mm a', isArabic ? 'ar' : 'en').format(widget.session.scheduledAt);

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
                onPressed: _busy ? null : () => _respond(false),
                child: Text(isArabic ? 'ماحضرتش' : 'I was not there'),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _respond(true),
                child: Text(isArabic ? 'تأكيد' : 'Confirm'),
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
      title: Text(isArabic ? 'ماحضرتش الحصة دي؟' : 'Were you not at this session?'),
      content: TextField(
        controller: controller,
        maxLength: 200,
        decoration: InputDecoration(hintText: isArabic ? 'السبب (اختياري)' : 'Reason (optional)'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: Text(isArabic ? 'إرسال' : 'Send'),
        ),
      ],
    ),
  );
}

/// Remaining sessions per active package (pt.packages), with a trial badge and a
/// renew hint at 3 or fewer sessions left. Renders nothing without packages; says so when they
/// did not load.
class PackageSummaryCard extends ConsumerWidget {
  const PackageSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(activePackagesProvider);
    if (loaded.hasError && !(loaded.hasValue && ref.watch(keepLastDataProvider))) {
      // Nothing here would read as "you have no sessions left".
      return LoadFailed(
        compact: true,
        message: "Couldn't load your packages",
        messageAr: 'ماقدرناش نحمّل باقاتك',
        onRetry: () => ref.invalidate(activePackagesProvider),
      );
    }
    final packages = (loaded.valueOrNull ?? const <SessionPackageModel>[])
        .where((p) => p.status.toLowerCase() == 'active')
        .toList();
    if (packages.isEmpty) return const SizedBox.shrink();
    final timeToRenew = PackageBalance.of(packages).isLow;
    return Column(children: [for (final p in packages) _PackageRemaining(package: p, timeToRenew: timeToRenew)]);
  }
}

class _PackageRemaining extends StatelessWidget {
  final SessionPackageModel package;

  /// Every running package is almost used up. With a new one bought, the old one asks for nothing.
  final bool timeToRenew;

  const _PackageRemaining({required this.package, required this.timeToRenew});

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);
    final strings = JourneyStrings(isArabic);
    final balance = SessionsLeft.ofPackage(package);
    final total = package.totalSessions == 0 ? 1 : package.totalSessions;
    final low = timeToRenew && !package.isTrial;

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
              if (package.isTrial) _Badge(text: strings.freeTrial, color: AppColors.info),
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
                valueColor: AlwaysStoppedAnimation(low ? AppColors.warning : theme.colorScheme.primary),
              ),
            ),
            if (low) ...[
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
    final coach = package.trainerName ?? (isArabic ? 'مدربك' : 'your coach');
    if (!ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)) {
      return Text(
        isArabic ? 'اقتربت باقتك على الانتهاء، جدّدها من الاستقبال.' : 'Your package is almost used up — renew at the desk.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.warning),
      );
    }
    return InterestButton(
      packageId: package.id,
      label: isArabic ? 'جدّد مع $coach' : 'Renew with $coach',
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
      'Pending' => isArabic ? 'بانتظار تأكيدك' : 'Waiting for you',
      'Confirmed' => isArabic ? 'مؤكدة' : 'Confirmed',
      'Disputed' => isArabic ? 'قيد المراجعة' : 'Under review',
      'Reversed' => isArabic ? 'اترجّعت' : 'Taken back',
      _ => '',
    };
