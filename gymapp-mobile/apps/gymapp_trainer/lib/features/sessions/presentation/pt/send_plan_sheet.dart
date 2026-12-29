import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import 'sent_trial_plans.dart';

Future<void> showSendPlanSheet(BuildContext context, SendPlanSheet sheet) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => sheet,
    );

/// Note + recommended package size (no price: the desk prices it). With [sent], the plan as it was
/// sent, to read or correct.
class SendPlanSheet extends ConsumerStatefulWidget {
  final String packageId;
  final String clientName;
  final SentTrialPlan? sent;
  const SendPlanSheet({super.key, required this.packageId, required this.clientName, this.sent});

  @override
  ConsumerState<SendPlanSheet> createState() => _SendPlanSheetState();
}

class _SendPlanSheetState extends ConsumerState<SendPlanSheet> with SavesOnce {
  late final _note = TextEditingController(text: widget.sent?.note);

  /// What the coach picked; until then [_suggested].
  late int? _picked = widget.sent?.sessions;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String _t(String ar, String en) => _isArabic ? ar : en;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// The size closest to three times a week for a month.
  static int _suggested(List<int> sizes) => sizes.reduce((a, b) => (a - 12).abs() <= (b - 12).abs() ? a : b);

  Future<void> _send(int sessions) => saveOnce(() => _sendPlan(sessions));

  Future<void> _sendPlan(int sessions) async {
    final messenger = ScaffoldMessenger.of(context);
    final failure = _t('تعذّر الإرسال، حاول مرة أخرى', 'Could not send, please try again');
    final switchedOff = _t('ماتبعتتش: إرسال الخطة مقفول في الجيم دلوقتي.',
        'Not sent: sending plans is switched off for your gym now.');
    final done = widget.sent == null
        ? _t('تم إرسال الخطة للعميل', 'Plan sent to the client')
        : _t('تم حفظ التعديل', 'Changes saved');
    final sentNow = ref.read(plansSentNowProvider.notifier);
    final plan = SentTrialPlan(
        note: _note.text.trim(), sessions: sessions, sentAt: widget.sent?.sentAt ?? ref.read(clockProvider)());
    try {
      await ref.read(apiClientProvider).postVoid(ApiEndpoints.trialRecap(widget.packageId), data: plan.toJson());
      sentNow.update((plans) => {...plans, widget.packageId: plan});
      closeSelf();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on FeatureDisabledException {
      closeSelf();
      messenger.showSnackBar(SnackBar(content: Text(switchedOff)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Scrolls above the keyboard: on a short phone the note field, the sizes and the button do
    // not fit in what the keyboard leaves.
    return staysWhileSaving(SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [..._heading(context), _noteField(), ..._sizes(context)],
          ),
        ),
      ),
    ));
  }

  List<Widget> _heading(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Text(_t('خطة ${widget.clientName}', "${widget.clientName}'s plan"),
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      if (widget.sent case final sent?) ...[
        const SizedBox(height: 4),
        Text(
          _t('اتبعتت يوم ${sent.day(true)}. التعديل بيظهر في نفس الصفحة عند العميل، من غير إشعار تاني.',
              'Sent on ${sent.day(false)}. Changes show on the same page, without a second notification.'),
          key: const ValueKey('plan-sent-on'),
          style: theme.textTheme.bodySmall,
        ),
      ],
      const SizedBox(height: 12),
    ];
  }

  Widget _noteField() => TextField(
        controller: _note,
        maxLength: 500,
        maxLines: 4,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: _t('ملاحظاتك وخطتك', 'Your notes and plan'),
          hintText: _t('مثال: بداية قوية، نركز على الشكل الصحيح 3 مرات أسبوعيًا',
              'e.g. Strong start, focus on form, 3x a week'),
        ),
      );

  /// The gym's own sizes, the one already sent included, and the button that sends the choice.
  List<Widget> _sizes(BuildContext context) {
    final loaded = ref.watch(sellableSessionCountsProvider);
    final gyms = loaded.valueOrNull ?? (loaded.hasError ? recommendableSessionCounts : null);
    final sizes = gyms == null ? const <int>[] : ({...gyms, if (_picked != null) _picked!}.toList()..sort());
    final chosen = _picked ?? (sizes.isEmpty ? null : _suggested(sizes));
    return [
      Text(_t('الباقة المقترحة', 'Recommended package'), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final n in sizes)
            ChoiceChip(
              label: Text(_t(sessionsAr(n), '$n sessions')),
              selected: chosen == n,
              onSelected: (_) => setState(() => _picked = n),
            ),
        ],
      ),
      const SizedBox(height: 16),
      _sendButton(chosen),
    ];
  }

  Widget _sendButton(int? sessions) {
    final canSend = !isSaving && sessions != null && _note.text.trim().isNotEmpty;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: canSend ? () => _send(sessions) : null,
        child: isSaving
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(widget.sent == null
                ? _t('إرسال للعميل', 'Send to client')
                : _t('احفظ التعديل', 'Save changes')),
      ),
    );
  }
}
