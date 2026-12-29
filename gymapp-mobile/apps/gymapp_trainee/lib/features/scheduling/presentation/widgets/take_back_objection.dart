import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../providers/scheduling_providers.dart';
import 'pt_session_widgets.dart';

/// "I was not there" sits next to the button that confirms, and gets pressed by mistake: until
/// reception has answered, the session's page takes it back.
class TakeBackObjection extends ConsumerStatefulWidget {
  final String sessionId;

  const TakeBackObjection({super.key, required this.sessionId});

  @override
  ConsumerState<TakeBackObjection> createState() => _TakeBackObjectionState();
}

class _TakeBackObjectionState extends ConsumerState<TakeBackObjection> {
  bool _busy = false;

  Future<void> _confirm() async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final messenger = ScaffoldMessenger.of(context);
    final app = appOf(context);
    setState(() => _busy = true);
    try {
      await app.read(apiClientProvider).postVoid(ApiEndpoints.sessionMemberConfirm(widget.sessionId));
      readSessionsAgain(app);
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'الحصة اتأكدت، والاستقبال عنده خبر' : 'Session confirmed. Reception has been told'),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(answerNotTaken(e, isArabic, app))));
    } finally {
      app.invalidate(sessionDetailProvider(widget.sessionId));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: _busy ? null : _confirm,
        child: Text(isArabic ? 'لا، حضرتها' : 'No, I was there'),
      ),
    );
  }
}
