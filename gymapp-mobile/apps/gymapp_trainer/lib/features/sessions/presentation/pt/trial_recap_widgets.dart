import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';
import 'finished_packages.dart';

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';

/// Trials whose free sessions are used up while the client never had a paid package with this coach.
/// A client who bought one and finished it is asked to renew instead (see [finishedPackagesProvider]).
final finishedTrialsProvider = Provider.autoDispose<List<SessionPackageModel>>((ref) {
  final all = ref.watch(allClientPackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
  return all
      .where((p) => p.isTrial && p.status.toLowerCase() == 'exhausted')
      .where((p) => sessionsLeftFor(all, p.memberId) == ClientSessionsLeft.finishedTrial)
      .toList();
});

/// Trials whose plan the coach sent since the app opened, by package id, so the row says so and
/// the coach does not send it twice. (The API does not report a sent plan on the package yet,
/// so this does not survive an app restart.)
final sentTrialPlansProvider = StateProvider<Set<String>>((ref) => const <String>{});

/// pt.trial_recap — "Trials to follow up": each finished trial with a "Send plan" button.
/// Renders nothing when there are none.
class FinishedTrialsPanel extends ConsumerWidget {
  const FinishedTrialsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trials = ref.watch(finishedTrialsProvider);
    if (trials.isEmpty) return const SizedBox.shrink();
    final isArabic = _isArabic(context);
    final names = ref.watch(clientNameByIdProvider);
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isArabic ? 'تجارب انتهت — أرسل الخطة' : 'Finished trials — send the plan',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            isArabic ? 'خطة قصيرة منك تزيد فرصة اشتراك العميل.' : 'A short plan from you makes the client far more likely to sign up.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final t in trials)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(t.memberName ?? names[t.memberId] ?? (isArabic ? 'عميل' : 'Client'), maxLines: 2, overflow: TextOverflow.ellipsis)),
                SendPlanButton(package: t, clientName: t.memberName ?? names[t.memberId] ?? ''),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Opens the "Send plan" sheet for a trial. Renders nothing for paid packages or while
/// pt.trial_recap is off.
class SendPlanButton extends ConsumerWidget {
  final SessionPackageModel package;
  final String clientName;
  const SendPlanButton({super.key, required this.package, required this.clientName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!package.isTrial || !ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrialRecap))) {
      return const SizedBox.shrink();
    }
    final isArabic = _isArabic(context);
    if (ref.watch(sentTrialPlansProvider).contains(package.id)) {
      return Padding(
        key: ValueKey('plan-sent-${package.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(isArabic ? 'اتبعتت ✓' : 'Sent ✓',
            style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w600)),
      );
    }
    return TextButton.icon(
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => SendPlanSheet(packageId: package.id, clientName: clientName),
      ),
      icon: const Icon(Icons.send_outlined, size: 18),
      label: Text(isArabic ? 'أرسل الخطة' : 'Send plan'),
    );
  }
}

/// Note + recommended package size (no price: the desk prices it).
class SendPlanSheet extends ConsumerStatefulWidget {
  final String packageId;
  final String clientName;
  const SendPlanSheet({super.key, required this.packageId, required this.clientName});

  @override
  ConsumerState<SendPlanSheet> createState() => _SendPlanSheetState();
}

class _SendPlanSheetState extends ConsumerState<SendPlanSheet> with SavesOnce {
  final _note = TextEditingController();
  int _sessions = 12;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() => saveOnce(_sendPlan);

  Future<void> _sendPlan() async {
    final isArabic = _isArabic(context);
    final messenger = ScaffoldMessenger.of(context);
    final sent = ref.read(sentTrialPlansProvider.notifier);
    try {
      await ref.read(apiClientProvider).postVoid(
            ApiEndpoints.trialRecap(widget.packageId),
            data: {'note': _note.text.trim(), 'recommendedSessions': _sessions},
          );
      sent.update((plans) => {...plans, widget.packageId});
      closeSelf();
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'تم إرسال الخطة للعميل' : 'Plan sent to the client'),
      ));
    } on FeatureDisabledException {
      closeSelf();
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic
            ? 'ماتبعتتش: إرسال الخطة مقفول في الجيم دلوقتي.'
            : 'Not sent: sending plans is switched off for your gym now.'),
      ));
    } catch (_) {
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);
    final canSend = !isSaving && _note.text.trim().isNotEmpty;

    // Scrolls above the keyboard: on a short phone the note field, the sizes and the button do
    // not fit in what the keyboard leaves.
    return staysWhileSaving(SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isArabic ? 'خطة ${widget.clientName}' : "${widget.clientName}'s plan",
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                maxLength: 500,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: isArabic ? 'ملاحظاتك وخطتك' : 'Your notes and plan',
                  hintText: isArabic ? 'مثال: بداية قوية، نركز على الشكل الصحيح 3 مرات أسبوعيًا' : 'e.g. Strong start, focus on form, 3x a week',
                ),
              ),
              Text(isArabic ? 'الباقة المقترحة' : 'Recommended package', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in recommendableSessionCounts)
                    ChoiceChip(
                      label: Text(isArabic ? sessionsAr(n) : '$n sessions'),
                      selected: _sessions == n,
                      onSelected: (_) => setState(() => _sessions = n),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: canSend ? _send : null,
                  child: isSaving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(isArabic ? 'إرسال للعميل' : 'Send to client'),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}
