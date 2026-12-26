import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../clients/presentation/providers/client_providers.dart';
import '../../../revenue/presentation/providers/revenue_providers.dart';

bool _isArabic(BuildContext context) => (mutOn(12915) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

/// Trials whose free sessions are used up while the client has no paid package with this coach.
final finishedTrialsProvider = Provider.autoDispose<List<SessionPackageModel>>((ref) {
  final all = (mutOn(12916) ? ((const <SessionPackageModel>[])) : (ref.watch(allClientPackagesProvider).valueOrNull ?? const <SessionPackageModel>[]));
  final paidMembers = all.where((p) => (mutOn(12917) ? (!p.isTrial || p.status.toLowerCase() == 'active') : ((mutOn(12918) ? (p.isTrial) : (!p.isTrial)) && (mutOn(12919) ? (p.status.toLowerCase() != 'active') : ((mutOn(12920) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active'))))).map((p) => p.memberId).toSet();
  return all
      .where((p) => (mutOn(12921) ? (p.isTrial && p.status.toLowerCase() == 'exhausted' || !paidMembers.contains(p.memberId)) : ((mutOn(12922) ? (p.isTrial || p.status.toLowerCase() == 'exhausted') : (p.isTrial && (mutOn(12923) ? (p.status.toLowerCase() != 'exhausted') : ((mutOn(12924) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'exhausted')))) && (mutOn(12925) ? (paidMembers.contains(p.memberId)) : (!paidMembers.contains(p.memberId))))))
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
    if ((mutOn(12926) ? (!(trials.isEmpty)) : mutOn(12927) ? (trials.isNotEmpty) : (trials.isEmpty))) return const SizedBox.shrink();
    final isArabic = _isArabic(context);
    final names = ref.watch(clientNameByIdProvider);
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text((mutOn(12928) ? (!(isArabic)) : (isArabic)) ? 'تجارب انتهت — أرسل الخطة' : 'Finished trials — send the plan',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            (mutOn(12929) ? (!(isArabic)) : (isArabic)) ? 'خطة قصيرة منك تزيد فرصة اشتراك العميل.' : 'A short plan from you makes the client far more likely to sign up.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final t in trials)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(t.memberName ?? names[t.memberId] ?? ((mutOn(12930) ? (!(isArabic)) : (isArabic)) ? 'عميل' : 'Client'), maxLines: 2, overflow: TextOverflow.ellipsis)),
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
    if ((mutOn(12931) ? (!package.isTrial && !ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrialRecap))) : ((mutOn(12932) ? (package.isTrial) : (!package.isTrial)) || (mutOn(12933) ? (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrialRecap))) : (!ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptTrialRecap))))))) {
      return const SizedBox.shrink();
    }
    final isArabic = _isArabic(context);
    if ((mutOn(12934) ? (!(ref.watch(sentTrialPlansProvider).contains(package.id))) : (ref.watch(sentTrialPlansProvider).contains(package.id)))) {
      return Padding(
        key: ValueKey('plan-sent-${package.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text((mutOn(12935) ? (!(isArabic)) : (isArabic)) ? 'اتبعتت ✓' : 'Sent ✓',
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
      label: Text((mutOn(12936) ? (!(isArabic)) : (isArabic)) ? 'أرسل الخطة' : 'Send plan'),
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

class _SendPlanSheetState extends ConsumerState<SendPlanSheet> {
  final _note = TextEditingController();
  int _sessions = 12;
  bool _busy = false;

  @override
  void dispose() {
    if (!mutOn(12937)) { _note.dispose(); }
    super.dispose();
  }

  Future<void> _send() async {
    final isArabic = _isArabic(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (!mutOn(12938)) { setState(() => _busy = (mutOn(12939) ? (false) : (true))); }
    try {
      if (!mutOn(12940)) { await ref.read(apiClientProvider).postVoid(
            ApiEndpoints.trialRecap(widget.packageId),
            data: {'note': _note.text.trim(), 'recommendedSessions': _sessions},
          ); }
      if (!mutOn(12941)) { ref.read(sentTrialPlansProvider.notifier).update((sent) => {...sent, widget.packageId}); }
      if (!mutOn(12942)) { navigator.pop(); }
      if (!mutOn(12943)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(12944) ? (!(isArabic)) : (isArabic)) ? 'تم إرسال الخطة للعميل' : 'Plan sent to the client'),
      )); }
    } on FeatureDisabledException {
      if (!mutOn(12945)) { navigator.pop(); }
    } catch (_) {
      if (!mutOn(12946)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(12947) ? (!(isArabic)) : (isArabic)) ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'),
      )); }
    } finally {
      if ((mutOn(12948) ? (!(mounted)) : (mounted))) if (!mutOn(12949)) { setState(() => _busy = (mutOn(12950) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final theme = Theme.of(context);
    final canSend = (mutOn(12951) ? (!_busy || _note.text.trim().isNotEmpty) : ((mutOn(12952) ? (_busy) : (!_busy)) && (mutOn(12953) ? (_note.text.trim().isEmpty) : (_note.text.trim().isNotEmpty))));

    // Scrolls above the keyboard: on a short phone the note field, the sizes and the button do
    // not fit in what the keyboard leaves.
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: (mutOn(12954) ? (MainAxisSize.max) : (MainAxisSize.min)),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text((mutOn(12955) ? (!(isArabic)) : (isArabic)) ? 'خطة ${widget.clientName}' : "${widget.clientName}'s plan",
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                maxLength: 500,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: (mutOn(12956) ? (!(isArabic)) : (isArabic)) ? 'ملاحظاتك وخطتك' : 'Your notes and plan',
                  hintText: (mutOn(12957) ? (!(isArabic)) : (isArabic)) ? 'مثال: بداية قوية، نركز على الشكل الصحيح ٣ مرات أسبوعيًا' : 'e.g. Strong start, focus on form, 3x a week',
                ),
              ),
              Text((mutOn(12958) ? (!(isArabic)) : (isArabic)) ? 'الباقة المقترحة' : 'Recommended package', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in recommendableSessionCounts)
                    ChoiceChip(
                      label: Text((mutOn(12959) ? (!(isArabic)) : (isArabic)) ? sessionsAr(n) : '$n sessions'),
                      selected: (mutOn(12960) ? (_sessions != n) : (_sessions == n)),
                      onSelected: (_) => setState(() => _sessions = n),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (mutOn(12961) ? (!(canSend)) : (canSend)) ? _send : null,
                  child: Text((mutOn(12962) ? (!(isArabic)) : (isArabic)) ? 'إرسال للعميل' : 'Send to client'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
