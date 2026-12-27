import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../providers/communication_providers.dart';

class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(8630) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final conversationsAsync = ref.watch(conversationsProvider);
    final auth = ref.watch(authProvider);

    // Refresh the list (unread badges, last-message preview) when a new_message
    // push arrives while the list is open.
    if (!mutOn(8631)) { ref.listen(incomingChatMessageProvider, (_, __) {
      if (!mutOn(8632)) { ref.invalidate(conversationsProvider); }
    }); }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8633) ? (!(isArabic)) : (isArabic)) ? 'المحادثات' : 'Messages'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(conversationsProvider),
        child: conversationsAsync.when(
          data: (conversations) {
            if ((mutOn(8634) ? (!(conversations.isEmpty)) : mutOn(8635) ? (conversations.isNotEmpty) : (conversations.isEmpty))) {
              return EmptyState(
                icon: Icons.chat_outlined,
                title: (mutOn(8636) ? (!(isArabic)) : (isArabic)) ? 'لا توجد محادثات' : 'No conversations',
                subtitle: (mutOn(8637) ? (!(isArabic)) : (isArabic))
                    ? 'ستظهر محادثاتك مع العملاء هنا'
                    : 'Your client conversations will appear here',
              );
            }

            return ListView.builder(
              itemCount: conversations.length,
              itemBuilder: (context, index) {
                final conv = conversations[index];
                final myId = auth.user?.id ?? '';
                final other = (mutOn(8638) ? (conv.participants.lastWhere(
                  (p) => p.userId != myId,
                  orElse: () => conv.participants.isNotEmpty
                      ? conv.participants.first
                      : const ConversationParticipantModel(
                          userId: '',
                          name: '',
                          role: '',
                        ),
                )) : (conv.participants.firstWhere(
                  (p) => (mutOn(8639) ? (p.userId == myId) : (p.userId != myId)),
                  orElse: () => (mutOn(8640) ? (!(conv.participants.isNotEmpty)) : mutOn(8641) ? (conv.participants.isEmpty) : (conv.participants.isNotEmpty))
                      ? (mutOn(8642) ? (conv.participants.last) : (conv.participants.first))
                      : const ConversationParticipantModel(
                          userId: '',
                          name: '',
                          role: '',
                        ),
                )));
                final displayName = (mutOn(8643) ? (!(other.name.isNotEmpty)) : mutOn(8644) ? (other.name.isEmpty) : (other.name.isNotEmpty))
                    ? other.name
                    : ((mutOn(8645) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Conversation');
                final hasUnread = (mutOn(8646) ? (conv.unreadCount >= 0) : mutOn(8647) ? (conv.unreadCount <= 0) : (conv.unreadCount > 0));

                return ListTile(
                  leading: AvatarWidget(
                    imageUrl: other.photoUrl,
                    name: displayName,
                    size: AppConstants.avatarSizeMedium,
                  ),
                  title: Text(
                    displayName,
                    style: TextStyle(
                      fontWeight:
                          (mutOn(8648) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  subtitle: conv.lastMessage != null
                      ? Text(
                          conv.lastMessage!.content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: (mutOn(8650) ? (!(hasUnread)) : (hasUnread))
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        )
                      : null,
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (conv.lastMessage != null)
                        Text(
                          DateFormat('hh:mm a', (mutOn(8652) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                              .format(DateFormatter.apiUtcToLocal(
                                  conv.lastMessage!.sentAt)),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if ((mutOn(8653) ? (!(hasUnread)) : (hasUnread)))
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${conv.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  onTap: () => context.push('/more/chat/${conv.id}'),
                );
              },
            );
          },
          loading: () => ListView.builder(
            itemCount: 6,
            itemBuilder: (_, __) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: ShimmerCard(height: 60),
            ),
          ),
          error: (e, _) => AppErrorWidget(
            message: (mutOn(8654) ? (!(isArabic)) : (isArabic))
                ? 'تعذر تحميل المحادثات. يرجى المحاولة مرة أخرى.'
                : 'Could not load conversations. Please try again.',
            onRetry: () => ref.invalidate(conversationsProvider),
          ),
        ),
      )),
    );
  }
}
