import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_refresh.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import 'current_coach.dart';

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
    final done = _t('الحصة اترجّعت ومابقتش محسوبة', 'The session was taken back and no longer counts');
    final package = _package(ref.read);
    setState(() => _error = null);
    try {
      await ref
          .read(apiClientProvider)
          .postVoid(ApiEndpoints.sessionReverse(widget.session.id), data: {'reason': _reason.text.trim()});
      refreshDeskNumbers(container, widget.session.memberId);
      if (package != null) unawaited(refreshOnceCounted(container, package));
      closeSelf();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) setState(() => _error = staffErrorText(e, isArabic: _isArabic));
    }
  }

  /// The package that counted it, when the server says which.
  SessionPackageModel? _package(T Function<T>(ProviderListenable<T>) read) => read(memberAllPackagesProvider(widget.session.memberId))
      .valueOrNull
      ?.where((p) => p.id == widget.session.packageId)
      .firstOrNull;

  /// «هترجع لباقة 10 حصص: باقي 7 حصص، وهيبقى 8 حصص.»
  String get _whatWillHappen {
    final package = _package(ref.watch);
    if (package == null) return _t('هترجع لباقة العضو، ومش هتتحسب للكابتن.', "It goes back to the member's package and stops counting for the coach.");
    if (package.isCancelled) {
      return _t('مش هتتحسب على العضو ولا للكابتن. الباقة نفسها اتلغى باقيها، فمفيش حصة هترجع لها.',
          'It stops counting for the member and the coach. The rest of its package was cancelled, so no session is added to it.');
    }
    final name = packageDisplayName(package.packageName ?? package.name, _isArabic);
    final left = package.remainingSessions;
    return _t('هترجع لـ«$name»: باقي دلوقتي $left من ${package.totalSessions}، وهيبقى الباقي ${left + 1}. ومش هتتحسب للكابتن.',
        'It goes back to "$name": $left of ${package.totalSessions} left now, ${left + 1} after it. It stops counting for the coach.');
  }

  /// The usual reasons, one tap each; the desk may write its own.
  List<String> get _usual => _isArabic
      ? const ['اتسجلت لعضو تاني', 'اليوم غلط', 'اتسجلت مرتين']
      : const ['Recorded for another member', 'Wrong day', 'Recorded twice'];

  void _pick(String reason) => setState(() => _reason.text = reason);

  @override
  Widget build(BuildContext context) => staysWhileSaving(AlertDialog(
        scrollable: true,
        title: Text(_t('ترجّع الحصة دي؟', 'Take this session back?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.day, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(_whatWillHappen, key: const ValueKey('take-back-question')),
            const SizedBox(height: 4),
            Text(_t('هيوصل خبر للعضو والكابتن.', 'The member and the coach are told.'), style: Theme.of(context).textTheme.bodySmall),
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
            child: Text(_t('رجّعها', 'Take back')),
          ),
        ],
      ));
}
