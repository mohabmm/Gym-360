import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';

/// The desk takes back a session that was recorded by mistake, with a written reason: it goes back
/// to the member's package, and the member and the coach are told. [day] is how the page shows it.
Future<void> takeSessionBack(BuildContext context, SessionModel session, {required String day}) => showDialog<void>(
      context: context,
      builder: (_) => _TakeBackDialog(session: session, day: day),
    );

class _TakeBackDialog extends ConsumerStatefulWidget {
  final SessionModel session;
  final String day;

  const _TakeBackDialog({required this.session, required this.day});

  @override
  ConsumerState<_TakeBackDialog> createState() => _TakeBackDialogState();
}

class _TakeBackDialogState extends ConsumerState<_TakeBackDialog> with SavesOnce {
  final _reason = TextEditingController();
  String? _error;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String _t(String ar, String en) => _isArabic ? ar : en;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final done = _t('الحصة رجعت للباقة', 'The session is back in the package');
    setState(() => _error = null);
    try {
      await ref
          .read(apiClientProvider)
          .postVoid(ApiEndpoints.sessionReverse(widget.session.id), data: {'reason': _reason.text.trim()});
      refreshDeskNumbers(container, widget.session.memberId);
      closeSelf();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: _isArabic));
    }
  }

  /// The usual reasons, one tap each; the desk may write its own.
  List<String> get _usual => _isArabic
      ? const ['اتسجلت لعضو تاني', 'اليوم غلط', 'اتسجلت مرتين']
      : const ['Recorded for another member', 'Wrong day', 'Recorded twice'];

  void _pick(String reason) => setState(() => _reason.text = reason);

  @override
  Widget build(BuildContext context) => staysWhileSaving(AlertDialog(
        scrollable: true,
        title: Text(_t('ترجّع الحصة دي للباقة؟', 'Take this session back?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.day, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(_t('هترجع لباقة العضو، وهيوصله خبر هو والكابتن.', 'It goes back to the package, and the member and the coach are told.')),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final reason in _usual) ActionChip(label: Text(reason), onPressed: isSaving ? null : () => _pick(reason)),
            ]),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('take-back-reason'),
              controller: _reason,
              maxLength: 500,
              maxLines: 2,
              minLines: 1,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: _t('السبب', 'Reason'), errorText: _error, errorMaxLines: 3),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: isSaving ? null : closeSelf, child: Text(_t('إلغاء', 'Cancel'))),
          FilledButton(
            key: const ValueKey('take-back-confirm'),
            onPressed: isSaving || _reason.text.trim().isEmpty ? null : () => saveOnce(_send),
            child: Text(_t('رجّعها للباقة', 'Take back')),
          ),
        ],
      ));
}
