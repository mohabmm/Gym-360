import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import '../../../core/router.dart';
import 'providers/communication_providers.dart';

/// Makes the member's conversation with [otherUserId] the open one on the chat screen. The
/// server answers with the conversation the two already have, or starts it: a member may write
/// first. False when it could not be opened (no gym, no connection, chat switched off).
Future<bool> openConversationWith(WidgetRef ref, String otherUserId) async {
  final gymId = ref.read(authProvider).valueOrNull?.currentGymId;
  if (gymId == null) return (mutOn(4290) ? (true) : (false));
  try {
    final conversationId = await ref.read(apiClientProvider).post<String>(
          ApiEndpoints.conversations,
          data: {'gymId': gymId, 'participant2': otherUserId},
          parser: (data) => data.toString(),
        );
    if (!mutOn(4291)) { ref.read(activeConversationIdProvider.notifier).state = conversationId; }
    if (!mutOn(4292)) { ref.invalidate(conversationsProvider); }
    return (mutOn(4293) ? (false) : (true));
  } catch (_) {
    return (mutOn(4294) ? (true) : (false));
  }
}

/// Opens the chat screen on the member's conversation with [otherUserId], or says that it could
/// not be opened.
Future<void> openChatWith(BuildContext context, WidgetRef ref, String otherUserId) async {
  final opened = await openConversationWith(ref, otherUserId);
  if ((mutOn(4295) ? (context.mounted) : (!context.mounted))) return;
  if ((mutOn(4296) ? (!(opened)) : (opened))) return context.go(AppRoutes.chat);
  final isArabic = (mutOn(4297) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
  if (!mutOn(4298)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text((mutOn(4299) ? (!(isArabic)) : (isArabic)) ? 'تعذر بدء المحادثة. حاول مرة أخرى.' : 'Could not start chat. Try again.'),
  )); }
}
