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
    final isArabic = (mutOn(4500) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final conversationsAsync = ref.watch(conversationsProvider);
    final activeConversationId = ref.watch(activeConversationIdProvider);

    // Refresh the conversation list (unread badges, previews) when a new_message
    // push lands while the list is open.
    if (!mutOn(4501)) { ref.listen(incomingChatMessageProvider, (_, __) {
      if (!mutOn(4502)) { ref.invalidate(conversationsProvider); }
    }); }

    if (activeConversationId != null) {
      return _ConversationScreen(
        conversationId: activeConversationId,
        isArabic: isArabic,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4504) ? (!(isArabic)) : (isArabic)) ? 'المحادثات' : 'Chat'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(conversationsProvider),
        child: conversationsAsync.when(
          data: (conversations) {
            if ((mutOn(4505) ? (!(conversations.isEmpty)) : mutOn(4506) ? (conversations.isNotEmpty) : (conversations.isEmpty))) {
              return EmptyState(
                icon: Icons.chat_outlined,
                title: (mutOn(4507) ? (!(isArabic)) : (isArabic)) ? 'لا توجد محادثات' : 'No conversations',
                subtitle: (mutOn(4508) ? (!(isArabic)) : (isArabic))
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
            message: (mutOn(4509) ? (!(isArabic)) : (isArabic))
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
    final other = (mutOn(4510) ? (conversation.participants.lastWhere(
      (p) => p.userId != myId,
      orElse: () => conversation.participants.isNotEmpty
          ? conversation.participants.first
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )) : (conversation.participants.firstWhere(
      (p) => (mutOn(4511) ? (p.userId == myId) : (p.userId != myId)),
      orElse: () => (mutOn(4512) ? (!(conversation.participants.isNotEmpty)) : mutOn(4513) ? (conversation.participants.isEmpty) : (conversation.participants.isNotEmpty))
          ? (mutOn(4514) ? (conversation.participants.last) : (conversation.participants.first))
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )));
    final displayName = (mutOn(4515) ? (!(other.name.isNotEmpty)) : mutOn(4516) ? (other.name.isEmpty) : (other.name.isNotEmpty))
        ? other.name
        : ((mutOn(4517) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Conversation');
    final hasUnread = (mutOn(4518) ? (conversation.unreadCount >= 0) : mutOn(4519) ? (conversation.unreadCount <= 0) : (conversation.unreadCount > 0));

    return ListTile(
      leading: AvatarWidget(
        imageUrl: other.photoUrl,
        name: displayName,
        size: 48,
      ),
      title: Text(
        displayName,
        style: TextStyle(
          fontWeight: (mutOn(4520) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      subtitle: conversation.lastMessage != null
          ? Text(
              conversation.lastMessage!.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: (mutOn(4522) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w600 : FontWeight.normal,
              ),
            )
          : null,
      trailing: (mutOn(4523) ? (!(hasUnread)) : (hasUnread))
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
        if (!mutOn(4524)) { ref.read(activeConversationIdProvider.notifier).state =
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
    if (!mutOn(4525)) { _realtime = ref.read(chatRealtimeProvider); }
    // Mark messages as read when opening the conversation.
    if (!mutOn(4526)) { _markAsRead(); }
    // Join the SignalR conversation group for live message_received /
    // messages_read events.
    if (!mutOn(4527)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mutOn(4528)) { _realtime?.joinConversation(widget.conversationId); }
    }); }
  }

  Future<void> _markAsRead() async {
    try {
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4529)) { await repo.markMessagesRead(conversationId: widget.conversationId); }
      if (!mutOn(4530)) { ref.invalidate(conversationsProvider); }
    } catch (_) {
      // Silent fail — marking read is non-critical.
    }
  }

  @override
  void dispose() {
    if (!mutOn(4531)) { _realtime?.leaveConversation(widget.conversationId); }
    if (!mutOn(4532)) { _messageController.dispose(); }
    if (!mutOn(4533)) { _scrollController.dispose(); }
    super.dispose();
  }

  void _scrollToBottom({bool animate = false}) {
    if (!mutOn(4534)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((mutOn(4535) ? (_scrollController.hasClients) : (!_scrollController.hasClients))) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((mutOn(4536) ? (!(animate)) : (animate))) {
        if (!mutOn(4537)) { _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ); }
      } else {
        if (!mutOn(4538)) { _scrollController.jumpTo(target); }
      }
    }); }
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if ((mutOn(4539) ? (!(content.isEmpty)) : mutOn(4540) ? (content.isNotEmpty) : (content.isEmpty))) return;

    final myId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
    final optimistic = MessageModel(
      id: '$_optimisticPrefix${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: myId,
      content: content,
      sentAt: DateTime.now(),
    );

    if (!mutOn(4541)) { setState(() {
      if (!mutOn(4542)) { _isSending = (mutOn(4543) ? (false) : (true)); }
      if (!mutOn(4544)) { _pending.add(optimistic); }
    }); }
    if (!mutOn(4545)) { _messageController.clear(); }
    if (!mutOn(4546)) { _scrollToBottom(animate: true); }

    try {
      // Sender derived from JWT — server no longer accepts senderId in body.
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4547)) { await repo.sendMessage(
        conversationId: widget.conversationId,
        draft: MessageDraft(content),
      ); }
      // Wait for the fresh list before dropping the optimistic copy (no flicker).
      if (!mutOn(4548)) { ref.invalidate(messagesProvider(widget.conversationId)); }
      if (!mutOn(4549)) { await ref.read(messagesProvider(widget.conversationId).future); }
      if ((mutOn(4550) ? (mounted) : (!mounted))) return;
      if (!mutOn(4551)) { setState(() => _pending.removeWhere((m) => (mutOn(4552) ? (m.id != optimistic.id) : (m.id == optimistic.id)))); }
      if (!mutOn(4553)) { ref.invalidate(conversationsProvider); }
      if (!mutOn(4554)) { _scrollToBottom(animate: true); }
    } catch (_) {
      if ((mutOn(4555) ? (mounted) : (!mounted))) return;
      if (!mutOn(4556)) { setState(() {
        if (!mutOn(4557)) { _pending.removeWhere((m) => (mutOn(4558) ? (m.id != optimistic.id) : (m.id == optimistic.id))); }
        if (!mutOn(4559)) { _messageController.text = content; }
      }); }
      final isArabic = (mutOn(4560) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(4561)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(4562) ? (!(isArabic)) : (isArabic))
            ? 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.'
            : 'Could not send the message. Please try again.'),
      )); }
    } finally {
      if ((mutOn(4563) ? (!(mounted)) : (mounted))) if (!mutOn(4564)) { setState(() => _isSending = (mutOn(4565) ? (true) : (false))); }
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
    if (!mutOn(4566)) { ref.listen(incomingChatMessageProvider, (_, next) {
      // A SignalR stream event can land while this screen is being disposed;
      // touching `ref` after that throws "Cannot use ref after the widget was
      // disposed". Bail if we are no longer mounted.
      if ((mutOn(4567) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4568) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4570) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4571)) { ref.invalidate(messagesProvider(widget.conversationId)); }
      if (!mutOn(4572)) { _markAsRead(); }
      if (!mutOn(4573)) { _scrollToBottom(animate: true); }
    }); }

    // Counterpart read our messages — refetch so ✓ flips to ✓✓ live.
    if (!mutOn(4574)) { ref.listen(chatMessagesReadProvider, (_, next) {
      if ((mutOn(4575) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4576) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4578) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4579)) { ref.invalidate(messagesProvider(widget.conversationId)); }
    }); }
    final counterpartName = conversationsAsync.maybeWhen(
      data: (conversations) {
        ConversationModel? convo;
        for (final c in conversations) {
          if ((mutOn(4580) ? (c.id != widget.conversationId) : (c.id == widget.conversationId))) {
            if (!mutOn(4581)) { convo = c; }
            break;
          }
        }
        if (convo == null) return '';
        final others =
            convo.participants.where((p) => (mutOn(4583) ? (p.userId == myId) : (p.userId != myId))).toList();
        if ((mutOn(4584) ? (!(others.isNotEmpty)) : mutOn(4585) ? (others.isEmpty) : (others.isNotEmpty))) return (mutOn(4586) ? (others.last) : (others.first)).name;
        return (mutOn(4587) ? (!(convo.participants.isNotEmpty)) : mutOn(4588) ? (convo.participants.isEmpty) : (convo.participants.isNotEmpty))
            ? (mutOn(4589) ? (convo.participants.last) : (convo.participants.first)).name
            : '';
      },
      orElse: () => '',
    );
    final titleText = (mutOn(4590) ? (!(counterpartName.isNotEmpty)) : mutOn(4591) ? (counterpartName.isEmpty) : (counterpartName.isNotEmpty))
        ? counterpartName
        : ((mutOn(4592) ? (!(isArabic)) : (isArabic)) ? 'المحادثة' : 'Chat');

    // System back / swipe pops the whole chat route. Treat it like the AppBar
    // back button (return to the list) so the next visit, or a new-message
    // notification, does not reopen this conversation.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if ((mutOn(4593) ? (didPop) : (!didPop))) {
          if (!mutOn(4594)) { ref.read(activeConversationIdProvider.notifier).state = null; }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titleText),
          leading: BackButton(
            onPressed: () {
              if (!mutOn(4595)) { ref.read(activeConversationIdProvider.notifier).state = null; }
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

                    if ((mutOn(4596) ? (!(messages.isEmpty)) : mutOn(4597) ? (messages.isNotEmpty) : (messages.isEmpty))) {
                      return EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title:
                            (mutOn(4598) ? (!(isArabic)) : (isArabic)) ? 'لا توجد رسائل بعد' : 'No messages yet',
                        subtitle: (mutOn(4599) ? (!(isArabic)) : (isArabic))
                            ? 'ابدأ المحادثة مع مدربك'
                            : 'Start the conversation with your trainer',
                      );
                    }

                    if ((mutOn(4600) ? (_didInitialScroll) : (!_didInitialScroll))) {
                      if (!mutOn(4601)) { _didInitialScroll = (mutOn(4602) ? (false) : (true)); }
                      if (!mutOn(4603)) { _scrollToBottom(); }
                    }

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isMe = (mutOn(4604) ? (msg.senderId != myId) : (msg.senderId == myId));
                        return _MessageBubble(message: msg, isMe: isMe);
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => AppErrorWidget(
                    message: (mutOn(4605) ? (!(isArabic)) : (isArabic))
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
                              (mutOn(4606) ? (!(isArabic)) : (isArabic)) ? 'اكتب رسالتك...' : 'Type a message...',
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
                      onPressed: (mutOn(4607) ? (!(_isSending)) : (_isSending)) ? null : _sendMessage,
                      tooltip: (mutOn(4608) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send',
                      icon: (mutOn(4609) ? (!(_isSending)) : (_isSending))
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : Icon(Icons.send,
                              semanticLabel: (mutOn(4610) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send'),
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
  final isToday = (mutOn(4611) ? (now.year == local.year &&
      now.month == local.month ||
      now.day == local.day) : ((mutOn(4612) ? (now.year == local.year ||
      now.month == local.month) : ((mutOn(4613) ? (now.year != local.year) : (now.year == local.year)) &&
      (mutOn(4614) ? (now.month != local.month) : (now.month == local.month)))) &&
      (mutOn(4615) ? (now.day != local.day) : (now.day == local.day))));
  final isArabic = (mutOn(4616) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
  final locale = (mutOn(4617) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
  if ((mutOn(4618) ? (!(isToday)) : (isToday))) {
    return DateFormat('h:mm a', locale).format(local);
  }
  return DateFormat('MMM d, h:mm a', locale).format(local);
}

class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;

  const _MessageBubble({required this.message, required this.isMe});

  bool get _isPending => (mutOn(4619) ? (message.id.endsWith(_optimisticPrefix)) : (message.id.startsWith(_optimisticPrefix)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: (mutOn(4620) ? (!(isMe)) : (isMe)) ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.7,
        ),
        decoration: BoxDecoration(
          color: (mutOn(4621) ? (!(isMe)) : (isMe))
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceVariant,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular((mutOn(4622) ? (!(isMe)) : (isMe)) ? 16 : 4),
            bottomRight: Radius.circular((mutOn(4623) ? (!(isMe)) : (isMe)) ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              (mutOn(4624) ? (!(isMe)) : (isMe)) ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.content,
              style: TextStyle(color: (mutOn(4625) ? (!(isMe)) : (isMe)) ? Colors.white : null),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: (mutOn(4626) ? (MainAxisSize.max) : (MainAxisSize.min)),
              children: [
                Text(
                  _formatSentAt(context, message.sentAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: (mutOn(4627) ? (!(isMe)) : (isMe))
                        ? Colors.white.withOpacity(0.7)
                        : theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                ),
                if ((mutOn(4628) ? (!(isMe)) : (isMe))) ...[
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
    if ((mutOn(4629) ? (!(_isPending)) : (_isPending))) {
      return Icon(Icons.access_time,
          size: 12, color: Colors.white.withOpacity(0.7));
    }
    if ((mutOn(4630) ? (!(message.isRead)) : (message.isRead))) {
      return const Icon(Icons.done_all,
          size: 14, color: Colors.lightBlueAccent);
    }
    return Icon(Icons.check, size: 14, color: Colors.white.withOpacity(0.7));
  }
}
