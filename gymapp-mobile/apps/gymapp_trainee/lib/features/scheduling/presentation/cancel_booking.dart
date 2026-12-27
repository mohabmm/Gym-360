import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import '../data/models/scheduling_requests.dart';
import 'providers/scheduling_providers.dart';

/// Asks the member, then cancels their booking and reloads every list that counts it (what is
/// left to book too). True once the server has cancelled it; a refusal is told on the screen.
Future<bool> cancelBooking(BuildContext context, WidgetRef ref, String sessionId) async {
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final confirmed = await showDialog<bool>(context: context, builder: (_) => _CancelQuestion(isArabic: isArabic));
  if (confirmed != true || !context.mounted) return false;
  final memberId = ref.read(authProvider).valueOrNull?.user?.id;
  if (memberId == null) return false;
  try {
    await ref
        .read(schedulingRepositoryProvider)
        .cancelSession(SessionCancellation(sessionId: sessionId, cancelledBy: memberId));
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_failureText(e, isArabic: isArabic))));
    }
    return false;
  } finally {
    if (context.mounted) {
      ref
        ..invalidate(upcomingSessionsListProvider)
        ..invalidate(mySessionsAllProvider)
        ..invalidate(sessionDetailProvider(sessionId));
    }
  }
}

String _failureText(Object error, {required bool isArabic}) {
  if (error is ApiException && error.errorCode == 'Scheduling.InvalidStatusTransition') {
    return isArabic ? 'تعذر إلغاء الحصة بسبب تغير حالتها' : 'Cannot cancel — session status has changed';
  }
  return ConnectionErrorText.of(error, isArabic: isArabic) ??
      (isArabic ? 'تعذر إلغاء الحجز، حاول مرة أخرى.' : 'Could not cancel. Please try again.');
}

class _CancelQuestion extends StatelessWidget {
  final bool isArabic;

  const _CancelQuestion({required this.isArabic});

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(isArabic ? 'إلغاء الحجز' : 'Cancel session'),
        content: Text(isArabic ? 'هل تريد إلغاء هذه الحصة؟' : 'Cancel this session?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(isArabic ? 'تراجع' : 'Keep')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: Text(isArabic ? 'إلغاء الحجز' : 'Cancel'),
          ),
        ],
      );
}
