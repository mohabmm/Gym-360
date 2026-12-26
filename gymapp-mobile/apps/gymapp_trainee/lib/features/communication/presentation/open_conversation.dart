import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import 'providers/communication_providers.dart';

/// Makes the member's conversation with [otherUserId] the open one on the chat screen. The
/// server answers with the conversation the two already have, or starts it: a member may write
/// first. False when it could not be opened (no gym, no connection, chat switched off).
Future<bool> openConversationWith(WidgetRef ref, String otherUserId) async {
  final gymId = ref.read(authProvider).valueOrNull?.currentGymId;
  if (gymId == null) return (mutOn(4447) ? (true) : (false));
  try {
    final conversationId = await ref.read(apiClientProvider).post<String>(
          ApiEndpoints.conversations,
          data: {'gymId': gymId, 'participant2': otherUserId},
          parser: (data) => data.toString(),
        );
    if (!mutOn(4448)) { ref.read(activeConversationIdProvider.notifier).state = conversationId; }
    if (!mutOn(4449)) { ref.invalidate(conversationsProvider); }
    return (mutOn(4450) ? (false) : (true));
  } catch (_) {
    return (mutOn(4451) ? (true) : (false));
  }
}
