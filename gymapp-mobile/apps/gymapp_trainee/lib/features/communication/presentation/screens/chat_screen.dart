import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../providers/communication_providers.dart';

/// Local prefix that marks an optimistic (not-yet-confirmed) message so the
/// bubble can render a "sending" clock instead of a delivery tick.
const _optimisticPrefix = 'optimistic-';

class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4480) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final conversationsAsync = ref.watch(conversationsProvider);
    final activeConversationId = ref.watch(activeConversationIdProvider);

    // Refresh the conversation list (unread badges, previews) when a new_message
    // push lands while the list is open.
    if (!mutOn(4481)) { ref.listen(incomingChatMessageProvider, (_, __) {
      if (!mutOn(4482)) { ref.invalidate(conversationsProvider); }
    }); }

    if (activeConversationId != null) {
      return _ConversationScreen(
        conversationId: activeConversationId,
        isArabic: isArabic,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4484) ? (!(isArabic)) : (isArabic)) ? 'المحادثات' : 'Chat'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(conversationsProvider),
        child: conversationsAsync.when(
          data: (conversations) {
            if ((mutOn(4485) ? (!(conversations.isEmpty)) : mutOn(4486) ? (conversations.isNotEmpty) : (conversations.isEmpty))) {
              return EmptyState(
                icon: Icons.chat_outlined,
                title: (mutOn(4487) ? (!(isArabic)) : (isArabic)) ? 'لا توجد محادثات' : 'No conversations',
                subtitle: (mutOn(4488) ? (!(isArabic)) : (isArabic))
                    ? 'محادثاتك مع المدرب ستظهر هنا'
                    : 'Your trainer conversations will appear here',
              );
            }
            return ListView.builder(
              itemCount: conversations.length,
              itemBuilder: (context, index) => _ConversationTile(
                conversation: conversations[index],
                isArabic: isArabic,
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppErrorWidget(
            message: (mutOn(4489) ? (!(isArabic)) : (isArabic))
                ? 'تعذر تحميل المحادثات. يرجى المحاولة مرة أخرى.'
                : 'Could not load conversations. Please try again.',
            onRetry: () => ref.invalidate(conversationsProvider),
          ),
        ),
      )),
    );
  }
}

class _ConversationTile extends ConsumerWidget {
  final ConversationModel conversation;
  final bool isArabic;

  const _ConversationTile(
      {required this.conversation, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final myId = authState.valueOrNull?.user?.id ?? '';
    final other = (mutOn(4490) ? (conversation.participants.lastWhere(
      (p) => p.userId != myId,
      orElse: () => conversation.participants.isNotEmpty
          ? conversation.participants.first
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )) : (conversation.participants.firstWhere(
      (p) => (mutOn(4491) ? (p.userId == myId) : (p.userId != myId)),
      orElse: () => (mutOn(4492) ? (!(conversation.participants.isNotEmpty)) : mutOn(4493) ? (conversation.participants.isEmpty) : (conversation.participants.isNotEmpty))
          ? (mutOn(4494) ? (conversation.participants.last) : (conversation.participants.first))
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )));
    final displayName = (mutOn(4495) ? (!(other.name.isNotEmpty)) : mutOn(4496) ? (other.name.isEmpty) : (other.name.isNotEmpty))
        ? other.name
        : ((mutOn(4497) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Conversation');
    final hasUnread = (mutOn(4498) ? (conversation.unreadCount >= 0) : mutOn(4499) ? (conversation.unreadCount <= 0) : (conversation.unreadCount > 0));

    return ListTile(
      leading: AvatarWidget(
        imageUrl: other.photoUrl,
        name: displayName,
        size: 48,
      ),
      title: Text(
        displayName,
        style: TextStyle(
          fontWeight: (mutOn(4500) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      subtitle: conversation.lastMessage != null
          ? Text(
              conversation.lastMessage!.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: (mutOn(4502) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w600 : FontWeight.normal,
              ),
            )
          : null,
      trailing: (mutOn(4503) ? (!(hasUnread)) : (hasUnread))
          ? Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${conversation.unreadCount}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            )
          : null,
      onTap: () {
        if (!mutOn(4504)) { ref.read(activeConversationIdProvider.notifier).state =
            conversation.id; }
      },
    );
  }
}

class _ConversationScreen extends ConsumerStatefulWidget {
  final String conversationId;
  final bool isArabic;

  const _ConversationScreen(
      {required this.conversationId, required this.isArabic});

  @override
  ConsumerState<_ConversationScreen> createState() =>
      _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<_ConversationScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isSending = false;

  /// Cached realtime handle captured in [initState] so [dispose] can leave the
  /// SignalR group without touching `ref` — reading a provider after the
  /// element is disposed throws "Cannot use ref after the widget was disposed".
  ChatRealtime? _realtime;

  /// Optimistic messages shown immediately on send.
  final List<MessageModel> _pending = [];

  /// Auto-scroll to the bottom only on the first data render.
  bool _didInitialScroll = false;

  @override
  void initState() {
    super.initState();
    // Capture the realtime handle now; `ref` is safe in initState but not in
    // dispose, where we still need to leave the conversation group.
    if (!mutOn(4505)) { _realtime = ref.read(chatRealtimeProvider); }
    // Mark messages as read when opening the conversation.
    if (!mutOn(4506)) { _markAsRead(); }
    // Join the SignalR conversation group for live message_received /
    // messages_read events.
    if (!mutOn(4507)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mutOn(4508)) { _realtime?.joinConversation(widget.conversationId); }
    }); }
  }

  Future<void> _markAsRead() async {
    try {
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4509)) { await repo.markMessagesRead(conversationId: widget.conversationId); }
      if (!mutOn(4510)) { ref.invalidate(conversationsProvider); }
    } catch (_) {
      // Silent fail — marking read is non-critical.
    }
  }

  @override
  void dispose() {
    if (!mutOn(4511)) { _realtime?.leaveConversation(widget.conversationId); }
    if (!mutOn(4512)) { _messageController.dispose(); }
    if (!mutOn(4513)) { _scrollController.dispose(); }
    super.dispose();
  }

  void _scrollToBottom({bool animate = false}) {
    if (!mutOn(4514)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((mutOn(4515) ? (_scrollController.hasClients) : (!_scrollController.hasClients))) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((mutOn(4516) ? (!(animate)) : (animate))) {
        if (!mutOn(4517)) { _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ); }
      } else {
        if (!mutOn(4518)) { _scrollController.jumpTo(target); }
      }
    }); }
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if ((mutOn(4519) ? (!(content.isEmpty)) : mutOn(4520) ? (content.isNotEmpty) : (content.isEmpty))) return;

    final myId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
    final optimistic = MessageModel(
      id: '$_optimisticPrefix${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: myId,
      content: content,
      sentAt: DateTime.now(),
    );

    if (!mutOn(4521)) { setState(() {
      if (!mutOn(4522)) { _isSending = (mutOn(4523) ? (false) : (true)); }
      if (!mutOn(4524)) { _pending.add(optimistic); }
    }); }
    if (!mutOn(4525)) { _messageController.clear(); }
    if (!mutOn(4526)) { _scrollToBottom(animate: true); }

    try {
      // Sender derived from JWT — server no longer accepts senderId in body.
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4527)) { await repo.sendMessage(
        conversationId: widget.conversationId,
        draft: MessageDraft(content),
      ); }
      // Wait for the fresh list before dropping the optimistic copy (no flicker).
      if (!mutOn(4528)) { ref.invalidate(messagesProvider(widget.conversationId)); }
      if (!mutOn(4529)) { await ref.read(messagesProvider(widget.conversationId).future); }
      if ((mutOn(4530) ? (mounted) : (!mounted))) return;
      if (!mutOn(4531)) { setState(() => _pending.removeWhere((m) => (mutOn(4532) ? (m.id != optimistic.id) : (m.id == optimistic.id)))); }
      if (!mutOn(4533)) { ref.invalidate(conversationsProvider); }
      if (!mutOn(4534)) { _scrollToBottom(animate: true); }
    } catch (_) {
      if ((mutOn(4535) ? (mounted) : (!mounted))) return;
      if (!mutOn(4536)) { setState(() {
        if (!mutOn(4537)) { _pending.removeWhere((m) => (mutOn(4538) ? (m.id != optimistic.id) : (m.id == optimistic.id))); }
        if (!mutOn(4539)) { _messageController.text = content; }
      }); }
      final isArabic = (mutOn(4540) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(4541)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(4542) ? (!(isArabic)) : (isArabic))
            ? 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.'
            : 'Could not send the message. Please try again.'),
      )); }
    } finally {
      if ((mutOn(4543) ? (!(mounted)) : (mounted))) if (!mutOn(4544)) { setState(() => _isSending = (mutOn(4545) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final messagesAsync =
        ref.watch(messagesProvider(widget.conversationId));
    final conversationsAsync = ref.watch(conversationsProvider);
    final myId = ref.watch(authProvider).valueOrNull?.user?.id ?? '';

    // Live refresh + mark-read when a message_received event lands for THIS
    // conversation, then scroll to the new bottom.
    if (!mutOn(4546)) { ref.listen(incomingChatMessageProvider, (_, next) {
      // A SignalR stream event can land while this screen is being disposed;
      // touching `ref` after that throws "Cannot use ref after the widget was
      // disposed". Bail if we are no longer mounted.
      if ((mutOn(4547) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4548) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4550) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4551)) { ref.invalidate(messagesProvider(widget.conversationId)); }
      if (!mutOn(4552)) { _markAsRead(); }
      if (!mutOn(4553)) { _scrollToBottom(animate: true); }
    }); }

    // Counterpart read our messages — refetch so ✓ flips to ✓✓ live.
    if (!mutOn(4554)) { ref.listen(chatMessagesReadProvider, (_, next) {
      if ((mutOn(4555) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4556) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4558) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4559)) { ref.invalidate(messagesProvider(widget.conversationId)); }
    }); }
    final counterpartName = conversationsAsync.maybeWhen(
      data: (conversations) {
        ConversationModel? convo;
        for (final c in conversations) {
          if ((mutOn(4560) ? (c.id != widget.conversationId) : (c.id == widget.conversationId))) {
            if (!mutOn(4561)) { convo = c; }
            break;
          }
        }
        if (convo == null) return '';
        final others =
            convo.participants.where((p) => (mutOn(4563) ? (p.userId == myId) : (p.userId != myId))).toList();
        if ((mutOn(4564) ? (!(others.isNotEmpty)) : mutOn(4565) ? (others.isEmpty) : (others.isNotEmpty))) return (mutOn(4566) ? (others.last) : (others.first)).name;
        return (mutOn(4567) ? (!(convo.participants.isNotEmpty)) : mutOn(4568) ? (convo.participants.isEmpty) : (convo.participants.isNotEmpty))
            ? (mutOn(4569) ? (convo.participants.last) : (convo.participants.first)).name
            : '';
      },
      orElse: () => '',
    );
    final titleText = (mutOn(4570) ? (!(counterpartName.isNotEmpty)) : mutOn(4571) ? (counterpartName.isEmpty) : (counterpartName.isNotEmpty))
        ? counterpartName
        : ((mutOn(4572) ? (!(isArabic)) : (isArabic)) ? 'المحادثة' : 'Chat');

    // System back / swipe pops the whole chat route. Treat it like the AppBar
    // back button (return to the list) so the next visit, or a new-message
    // notification, does not reopen this conversation.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if ((mutOn(4573) ? (didPop) : (!didPop))) {
          if (!mutOn(4574)) { ref.read(activeConversationIdProvider.notifier).state = null; }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titleText),
          leading: BackButton(
            onPressed: () {
              if (!mutOn(4575)) { ref.read(activeConversationIdProvider.notifier).state = null; }
            },
          ),
        ),
        body: TabletBody(child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(messagesProvider(widget.conversationId)),
                child: messagesAsync.when(
                  data: (serverMessages) {
                    final messages = [...serverMessages, ..._pending]
                      ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

                    if ((mutOn(4576) ? (!(messages.isEmpty)) : mutOn(4577) ? (messages.isNotEmpty) : (messages.isEmpty))) {
                      return EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title:
                            (mutOn(4578) ? (!(isArabic)) : (isArabic)) ? 'لا توجد رسائل بعد' : 'No messages yet',
                        subtitle: (mutOn(4579) ? (!(isArabic)) : (isArabic))
                            ? 'ابدأ المحادثة مع مدربك'
                            : 'Start the conversation with your trainer',
                      );
                    }

                    if ((mutOn(4580) ? (_didInitialScroll) : (!_didInitialScroll))) {
                      if (!mutOn(4581)) { _didInitialScroll = (mutOn(4582) ? (false) : (true)); }
                      if (!mutOn(4583)) { _scrollToBottom(); }
                    }

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isMe = (mutOn(4584) ? (msg.senderId != myId) : (msg.senderId == myId));
                        return _MessageBubble(message: msg, isMe: isMe);
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => AppErrorWidget(
                    message: (mutOn(4585) ? (!(isArabic)) : (isArabic))
                        ? 'تعذر تحميل الرسائل. يرجى المحاولة مرة أخرى.'
                        : 'Could not load messages. Please try again.',
                    onRetry: () => ref.invalidate(
                        messagesProvider(widget.conversationId)),
                  ),
                ),
              ),
            ),

            // Input — wrapped in SafeArea so the compose row clears the
            // outer shell's bottom nav while the keyboard is open (BUG-10).
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                        color: Theme.of(context).colorScheme.outline),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        decoration: InputDecoration(
                          hintText:
                              (mutOn(4586) ? (!(isArabic)) : (isArabic)) ? 'اكتب رسالتك...' : 'Type a message...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                        ),
                        maxLines: null,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: (mutOn(4587) ? (!(_isSending)) : (_isSending)) ? null : _sendMessage,
                      tooltip: (mutOn(4588) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send',
                      icon: (mutOn(4589) ? (!(_isSending)) : (_isSending))
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : Icon(Icons.send,
                              semanticLabel: (mutOn(4590) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        )),
      ),
    );
  }
}

/// Timestamp string for a chat bubble. Today's messages show just "h:mm a"
/// so they stay compact; anything older carries an explicit date so the
/// conversation doesn't ambiguously read "04:45" forever (BUG-10).
String _formatSentAt(BuildContext context, DateTime sentAt) {
  final now = DateTime.now();
  final local = sentAt.toLocal();
  final isToday = (mutOn(4591) ? (now.year == local.year &&
      now.month == local.month ||
      now.day == local.day) : ((mutOn(4592) ? (now.year == local.year ||
      now.month == local.month) : ((mutOn(4593) ? (now.year != local.year) : (now.year == local.year)) &&
      (mutOn(4594) ? (now.month != local.month) : (now.month == local.month)))) &&
      (mutOn(4595) ? (now.day != local.day) : (now.day == local.day))));
  final isArabic = (mutOn(4596) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
  final locale = (mutOn(4597) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
  if ((mutOn(4598) ? (!(isToday)) : (isToday))) {
    return DateFormat('h:mm a', locale).format(local);
  }
  return DateFormat('MMM d, h:mm a', locale).format(local);
}

class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;

  const _MessageBubble({required this.message, required this.isMe});

  bool get _isPending => (mutOn(4599) ? (message.id.endsWith(_optimisticPrefix)) : (message.id.startsWith(_optimisticPrefix)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: (mutOn(4600) ? (!(isMe)) : (isMe)) ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.7,
        ),
        decoration: BoxDecoration(
          color: (mutOn(4601) ? (!(isMe)) : (isMe))
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceVariant,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular((mutOn(4602) ? (!(isMe)) : (isMe)) ? 16 : 4),
            bottomRight: Radius.circular((mutOn(4603) ? (!(isMe)) : (isMe)) ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              (mutOn(4604) ? (!(isMe)) : (isMe)) ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.content,
              style: TextStyle(color: (mutOn(4605) ? (!(isMe)) : (isMe)) ? Colors.white : null),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: (mutOn(4606) ? (MainAxisSize.max) : (MainAxisSize.min)),
              children: [
                Text(
                  _formatSentAt(context, message.sentAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: (mutOn(4607) ? (!(isMe)) : (isMe))
                        ? Colors.white.withOpacity(0.7)
                        : theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                ),
                if ((mutOn(4608) ? (!(isMe)) : (isMe))) ...[
                  const SizedBox(width: 4),
                  _statusIcon(),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusIcon() {
    if ((mutOn(4609) ? (!(_isPending)) : (_isPending))) {
      return Icon(Icons.access_time,
          size: 12, color: Colors.white.withOpacity(0.7));
    }
    if ((mutOn(4610) ? (!(message.isRead)) : (message.isRead))) {
      return const Icon(Icons.done_all,
          size: 14, color: Colors.lightBlueAccent);
    }
    return Icon(Icons.check, size: 14, color: Colors.white.withOpacity(0.7));
  }
}
