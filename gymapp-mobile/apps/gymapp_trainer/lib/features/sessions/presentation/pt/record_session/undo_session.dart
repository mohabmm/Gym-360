import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../core/error_text.dart';
import '../../../../../core/providers.dart';
import 'recorded_balances.dart';
import 'session_changed.dart';

/// The session a coach may undo, and whose it is.
class UndoTarget {
  final String id;
  final String clientId;

  const UndoTarget({required this.id, required this.clientId});
}

/// "Recorded by mistake? Undo it": asks once, gives the session back to the client's package, and
/// closes the sheet it stands on. The server allows it on the day the coach recorded it.
class UndoSessionButton extends ConsumerStatefulWidget {
  final UndoTarget session;

  const UndoSessionButton({super.key, required this.session});

  @override
  ConsumerState<UndoSessionButton> createState() => _UndoSessionButtonState();
}

class _UndoSessionButtonState extends ConsumerState<UndoSessionButton> with SavesOnce {
  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String _t(String ar, String en) => _isArabic ? ar : en;

  Future<void> _undo() async {
    if (await _agrees()) await saveOnce(_send);
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final done = _t('الحصة اتلغت ورجعت للباقة', 'Session undone. It is back in the package.');
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await ref.read(apiClientProvider).postVoid(ApiEndpoints.sessionUndo(widget.session.id));
      container.read(recordedBalancesProvider.notifier).forget(widget.session.clientId);
      refreshAfterSession(container, widget.session.clientId);
      closeSelf();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on ApiException catch (e) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(_refusal(e))));
    }
  }

  String _refusal(ApiException e) => (e.errorCode ?? '').contains('SessionUndoTooLate')
      ? _t('الحصة اتسجلت قبل النهارده. كلّم الاستقبال يرجّعها.', 'Recorded before today. Ask the desk to take it back.')
      : failureOf(context, e, ar: 'الحصة ما اتلغتش. جرّب تاني.', en: 'The session was not undone. Try again.');

  Future<bool> _agrees() async {
    final agrees = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(_t('تلغي الحصة دي؟', 'Undo this session?')),
        content: Text(_t('هترجع لباقة العميل، وهيوصله خبر.', "It goes back to the client's package, and they are told.")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(_t('سيبها', 'Keep it'))),
          FilledButton(
            key: const ValueKey('undo-session-yes'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(_t('الغيها', 'Undo it')),
          ),
        ],
      ),
    );
    return agrees ?? false;
  }

  @override
  Widget build(BuildContext context) => staysWhileSaving(TextButton.icon(
        key: const ValueKey('undo-session'),
        onPressed: isSaving ? null : _undo,
        icon: isSaving
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.undo, size: 18),
        label: Text(_t('اتسجّلت بالغلط؟ الغيها', 'Recorded by mistake? Undo it')),
      ));
}
