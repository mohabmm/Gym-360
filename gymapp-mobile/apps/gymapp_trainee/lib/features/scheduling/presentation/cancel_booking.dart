import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import '../data/models/scheduling_requests.dart';
import 'providers/scheduling_providers.dart';

/// Asks the member, then cancels their booking and reloads every list that counts it (what is
/// left to book too). True once the server has cancelled it; a refusal is told on the screen.
Future<bool> cancelBooking(BuildContext context, WidgetRef ref, String sessionId) async {
  final isArabic = (mutOn(6460) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
  final confirmed = await showDialog<bool>(context: context, builder: (_) => _CancelQuestion(isArabic: isArabic));
  if ((mutOn(6461) ? (confirmed != true && !context.mounted) : ((mutOn(6462) ? (confirmed == true) : (confirmed != (mutOn(6463) ? (false) : (true)))) || (mutOn(6464) ? (context.mounted) : (!context.mounted))))) return (mutOn(6465) ? (true) : (false));
  final memberId = ref.read(authProvider).valueOrNull?.user?.id;
  if (memberId == null) return (mutOn(6467) ? (true) : (false));
  try {
    if (!mutOn(6468)) { await ref
        .read(schedulingRepositoryProvider)
        .cancelSession(SessionCancellation(sessionId: sessionId, cancelledBy: memberId)); }
    return (mutOn(6469) ? (false) : (true));
  } catch (e) {
    if ((mutOn(6470) ? (!(context.mounted)) : (context.mounted))) {
      if (!mutOn(6471)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_failureText(e, isArabic: isArabic)))); }
    }
    return (mutOn(6472) ? (true) : (false));
  } finally {
    if ((mutOn(6473) ? (!(context.mounted)) : (context.mounted))) {
      if (!mutOn(6474)) { ref
        ..invalidate(upcomingSessionsListProvider)
        ..invalidate(mySessionsAllProvider)
        ..invalidate(sessionDetailProvider(sessionId)); }
    }
  }
}

String _failureText(Object error, {required bool isArabic}) {
  if (error is ApiException && (mutOn(6476) ? (error.errorCode != 'Scheduling.InvalidStatusTransition') : (error.errorCode == 'Scheduling.InvalidStatusTransition'))) {
    return (mutOn(6477) ? (!(isArabic)) : (isArabic)) ? 'تعذر إلغاء الحصة بسبب تغير حالتها' : 'Cannot cancel — session status has changed';
  }
  return (mutOn(6478) ? (((isArabic ? 'تعذر إلغاء الحجز، حاول مرة أخرى.' : 'Could not cancel. Please try again.'))) : (ConnectionErrorText.of(error, isArabic: isArabic) ??
      ((mutOn(6479) ? (!(isArabic)) : (isArabic)) ? 'تعذر إلغاء الحجز، حاول مرة أخرى.' : 'Could not cancel. Please try again.')));
}

class _CancelQuestion extends StatelessWidget {
  final bool isArabic;

  const _CancelQuestion({required this.isArabic});

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text((mutOn(6480) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحجز' : 'Cancel session'),
        content: Text((mutOn(6481) ? (!(isArabic)) : (isArabic)) ? 'هل تريد إلغاء هذه الحصة؟' : 'Cancel this session?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, (mutOn(6482) ? (true) : (false))), child: Text((mutOn(6483) ? (!(isArabic)) : (isArabic)) ? 'تراجع' : 'Keep')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, (mutOn(6484) ? (false) : (true))),
            child: Text((mutOn(6485) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحجز' : 'Cancel'),
          ),
        ],
      );
}
