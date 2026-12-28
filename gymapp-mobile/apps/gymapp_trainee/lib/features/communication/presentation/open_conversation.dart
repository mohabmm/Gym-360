import 'package:flutter/material.dart';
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
  if (gymId == null) return false;
  try {
    final conversationId = await ref.read(apiClientProvider).post<String>(
          ApiEndpoints.conversations,
          data: {'gymId': gymId, 'participant2': otherUserId},
          parser: (data) => data.toString(),
        );
    ref.read(activeConversationIdProvider.notifier).state = conversationId;
    ref.invalidate(conversationsProvider);
    return true;
  } catch (_) {
    return false;
  }
}

/// Opens the chat screen on the member's conversation with [otherUserId], or says that it could
/// not be opened.
Future<void> openChatWith(BuildContext context, WidgetRef ref, String otherUserId) async {
  final opened = await openConversationWith(ref, otherUserId);
  if (!context.mounted) return;
  if (opened) return context.go(AppRoutes.chat);
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(isArabic ? 'تعذر بدء المحادثة. حاول مرة أخرى.' : 'Could not start chat. Try again.'),
  ));
}
