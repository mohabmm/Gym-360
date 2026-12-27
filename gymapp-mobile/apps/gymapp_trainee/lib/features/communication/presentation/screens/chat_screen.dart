import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../providers/communication_providers.dart';
import '../sent_at_text.dart';

/// Local prefix that marks an optimistic (not-yet-confirmed) message so the
/// bubble can render a "sending" clock instead of a delivery tick.
const _optimisticPrefix = 'optimistic-';

class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4293) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final conversationsAsync = ref.watch(conversationsProvider);
    final activeConversationId = ref.watch(activeConversationIdProvider);

    // Refresh the conversation list (unread badges, previews) when a new_message
    // push lands while the list is open.
    if (!mutOn(4294)) { ref.listen(incomingChatMessageProvider, (_, __) {
      if (!mutOn(4295)) { ref.invalidate(conversationsProvider); }
    }); }

    if (activeConversationId != null) {
      return _ConversationScreen(
        conversationId: activeConversationId,
        isArabic: isArabic,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4297) ? (!(isArabic)) : (isArabic)) ? 'المحادثات' : 'Chat'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(conversationsProvider),
        child: conversationsAsync.when(
          data: (conversations) {
            if ((mutOn(4298) ? (!(conversations.isEmpty)) : mutOn(4299) ? (conversations.isNotEmpty) : (conversations.isEmpty))) {
              return EmptyState(
                icon: Icons.chat_outlined,
                title: (mutOn(4300) ? (!(isArabic)) : (isArabic)) ? 'لا توجد محادثات' : 'No conversations',
                subtitle: (mutOn(4301) ? (!(isArabic)) : (isArabic))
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
            message: (mutOn(4302) ? (!(isArabic)) : (isArabic))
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
    final other = (mutOn(4303) ? (conversation.participants.lastWhere(
      (p) => p.userId != myId,
      orElse: () => conversation.participants.isNotEmpty
          ? conversation.participants.first
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )) : (conversation.participants.firstWhere(
      (p) => (mutOn(4304) ? (p.userId == myId) : (p.userId != myId)),
      orElse: () => (mutOn(4305) ? (!(conversation.participants.isNotEmpty)) : mutOn(4306) ? (conversation.participants.isEmpty) : (conversation.participants.isNotEmpty))
          ? (mutOn(4307) ? (conversation.participants.last) : (conversation.participants.first))
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )));
    final displayName = (mutOn(4308) ? (!(other.name.isNotEmpty)) : mutOn(4309) ? (other.name.isEmpty) : (other.name.isNotEmpty))
        ? other.name
        : ((mutOn(4310) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Conversation');
    final hasUnread = (mutOn(4311) ? (conversation.unreadCount >= 0) : mutOn(4312) ? (conversation.unreadCount <= 0) : (conversation.unreadCount > 0));

    return ListTile(
      leading: AvatarWidget(
        imageUrl: other.photoUrl,
        name: displayName,
        size: 48,
      ),
      title: Text(
        displayName,
        style: TextStyle(
          fontWeight: (mutOn(4313) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      subtitle: conversation.lastMessage != null
          ? Text(
              conversation.lastMessage!.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: (mutOn(4315) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w600 : FontWeight.normal,
              ),
            )
          : null,
      trailing: (mutOn(4316) ? (!(hasUnread)) : (hasUnread))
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
        if (!mutOn(4317)) { ref.read(activeConversationIdProvider.notifier).state =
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
    if (!mutOn(4318)) { _realtime = ref.read(chatRealtimeProvider); }
    // Mark messages as read when opening the conversation.
    if (!mutOn(4319)) { _markAsRead(); }
    // Join the SignalR conversation group for live message_received /
    // messages_read events.
    if (!mutOn(4320)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mutOn(4321)) { _realtime?.joinConversation(widget.conversationId); }
    }); }
  }

  Future<void> _markAsRead() async {
    try {
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4322)) { await repo.markMessagesRead(conversationId: widget.conversationId); }
      if (!mutOn(4323)) { ref.invalidate(conversationsProvider); }
    } catch (_) {
      // Silent fail — marking read is non-critical.
    }
  }

  @override
  void dispose() {
    if (!mutOn(4324)) { _realtime?.leaveConversation(widget.conversationId); }
    if (!mutOn(4325)) { _messageController.dispose(); }
    if (!mutOn(4326)) { _scrollController.dispose(); }
    super.dispose();
  }

  void _scrollToBottom({bool animate = false}) {
    if (!mutOn(4327)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((mutOn(4328) ? (_scrollController.hasClients) : (!_scrollController.hasClients))) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((mutOn(4329) ? (!(animate)) : (animate))) {
        if (!mutOn(4330)) { _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ); }
      } else {
        if (!mutOn(4331)) { _scrollController.jumpTo(target); }
      }
    }); }
  }

  /// Waits for the fresh list, so the optimistic copy is dropped without a flicker. A failure
  /// here is the list's to show: the message was sent, and calling it unsent had it sent twice.
  Future<void> _reloadMessages(ProviderContainer app) async {
    if (!mutOn(4332)) { app
      ..invalidate(messagesProvider(widget.conversationId))
      ..invalidate(conversationsProvider); }
    try {
      if (!mutOn(4333)) { await app.read(messagesProvider(widget.conversationId).future); }
    } catch (_) {}
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if ((mutOn(4334) ? (!(content.isEmpty)) : mutOn(4335) ? (content.isNotEmpty) : (content.isEmpty))) return;

    final app = appOf(context);
    final myId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
    final optimistic = MessageModel(
      id: '$_optimisticPrefix${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: myId,
      content: content,
      sentAt: DateTime.now(),
    );

    if (!mutOn(4336)) { setState(() {
      if (!mutOn(4337)) { _isSending = (mutOn(4338) ? (false) : (true)); }
      if (!mutOn(4339)) { _pending.add(optimistic); }
    }); }
    if (!mutOn(4340)) { _messageController.clear(); }
    if (!mutOn(4341)) { _scrollToBottom(animate: true); }

    try {
      // Sender derived from JWT — server no longer accepts senderId in body.
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4342)) { await repo.sendMessage(
        conversationId: widget.conversationId,
        draft: MessageDraft(content),
      ); }
      if (!mutOn(4343)) { await _reloadMessages(app); }
      if ((mutOn(4344) ? (mounted) : (!mounted))) return;
      if (!mutOn(4345)) { setState(() => _pending.removeWhere((m) => (mutOn(4346) ? (m.id != optimistic.id) : (m.id == optimistic.id)))); }
      if (!mutOn(4347)) { _scrollToBottom(animate: true); }
    } catch (_) {
      if ((mutOn(4348) ? (mounted) : (!mounted))) return;
      if (!mutOn(4349)) { setState(() {
        if (!mutOn(4350)) { _pending.removeWhere((m) => (mutOn(4351) ? (m.id != optimistic.id) : (m.id == optimistic.id))); }
        // What they started to write meanwhile stays, under the one that did not go.
        if (!mutOn(4352)) { _messageController.text = [content, _messageController.text].where((t) => (mutOn(4353) ? (t.isEmpty) : (t.isNotEmpty))).join('\n'); }
      }); }
      final isArabic = (mutOn(4354) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(4355)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(4356) ? (!(isArabic)) : (isArabic))
            ? 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.'
            : 'Could not send the message. Please try again.'),
      )); }
    } finally {
      if ((mutOn(4357) ? (!(mounted)) : (mounted))) if (!mutOn(4358)) { setState(() => _isSending = (mutOn(4359) ? (true) : (false))); }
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
    if (!mutOn(4360)) { ref.listen(incomingChatMessageProvider, (_, next) {
      // A SignalR stream event can land while this screen is being disposed;
      // touching `ref` after that throws "Cannot use ref after the widget was
      // disposed". Bail if we are no longer mounted.
      if ((mutOn(4361) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4362) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4364) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4365)) { ref.invalidate(messagesProvider(widget.conversationId)); }
      if (!mutOn(4366)) { _markAsRead(); }
      if (!mutOn(4367)) { _scrollToBottom(animate: true); }
    }); }

    // Counterpart read our messages — refetch so ✓ flips to ✓✓ live.
    if (!mutOn(4368)) { ref.listen(chatMessagesReadProvider, (_, next) {
      if ((mutOn(4369) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4370) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4372) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4373)) { ref.invalidate(messagesProvider(widget.conversationId)); }
    }); }
    final counterpartName = conversationsAsync.maybeWhen(
      data: (conversations) {
        ConversationModel? convo;
        for (final c in conversations) {
          if ((mutOn(4374) ? (c.id != widget.conversationId) : (c.id == widget.conversationId))) {
            if (!mutOn(4375)) { convo = c; }
            break;
          }
        }
        if (convo == null) return '';
        final others =
            convo.participants.where((p) => (mutOn(4377) ? (p.userId == myId) : (p.userId != myId))).toList();
        if ((mutOn(4378) ? (!(others.isNotEmpty)) : mutOn(4379) ? (others.isEmpty) : (others.isNotEmpty))) return (mutOn(4380) ? (others.last) : (others.first)).name;
        return (mutOn(4381) ? (!(convo.participants.isNotEmpty)) : mutOn(4382) ? (convo.participants.isEmpty) : (convo.participants.isNotEmpty))
            ? (mutOn(4383) ? (convo.participants.last) : (convo.participants.first)).name
            : '';
      },
      orElse: () => '',
    );
    final titleText = (mutOn(4384) ? (!(counterpartName.isNotEmpty)) : mutOn(4385) ? (counterpartName.isEmpty) : (counterpartName.isNotEmpty))
        ? counterpartName
        : ((mutOn(4386) ? (!(isArabic)) : (isArabic)) ? 'المحادثة' : 'Chat');

    // System back / swipe pops the whole chat route. Treat it like the AppBar
    // back button (return to the list) so the next visit, or a new-message
    // notification, does not reopen this conversation.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if ((mutOn(4387) ? (didPop) : (!didPop))) {
          if (!mutOn(4388)) { ref.read(activeConversationIdProvider.notifier).state = null; }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titleText),
          leading: BackButton(
            onPressed: () {
              if (!mutOn(4389)) { ref.read(activeConversationIdProvider.notifier).state = null; }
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

                    if ((mutOn(4391) ? (messages.isNotEmpty) : mutOn(4390) ? (!(messages.isEmpty)) : (messages.isEmpty))) {
                      return EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title:
                            (mutOn(4392) ? (!(isArabic)) : (isArabic)) ? 'لا توجد رسائل بعد' : 'No messages yet',
                        subtitle: (mutOn(4393) ? (!(isArabic)) : (isArabic))
                            ? 'ابدأ المحادثة مع مدربك'
                            : 'Start the conversation with your trainer',
                      );
                    }

                    if ((mutOn(4394) ? (_didInitialScroll) : (!_didInitialScroll))) {
                      if (!mutOn(4395)) { _didInitialScroll = (mutOn(4396) ? (false) : (true)); }
                      if (!mutOn(4397)) { _scrollToBottom(); }
                    }

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isMe = (mutOn(4398) ? (msg.senderId != myId) : (msg.senderId == myId));
                        return _MessageBubble(message: msg, isMe: isMe);
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => AppErrorWidget(
                    message: (mutOn(4399) ? (!(isArabic)) : (isArabic))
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
                              (mutOn(4400) ? (!(isArabic)) : (isArabic)) ? 'اكتب رسالتك...' : 'Type a message...',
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
                      onPressed: (mutOn(4401) ? (!(_isSending)) : (_isSending)) ? null : _sendMessage,
                      tooltip: (mutOn(4402) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send',
                      icon: (mutOn(4403) ? (!(_isSending)) : (_isSending))
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : Icon(Icons.send,
                              semanticLabel: (mutOn(4404) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send'),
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

class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;

  const _MessageBubble({required this.message, required this.isMe});

  bool get _isPending => (mutOn(4405) ? (message.id.endsWith(_optimisticPrefix)) : (message.id.startsWith(_optimisticPrefix)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: (mutOn(4406) ? (!(isMe)) : (isMe)) ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.7,
        ),
        decoration: BoxDecoration(
          color: (mutOn(4407) ? (!(isMe)) : (isMe))
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceVariant,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular((mutOn(4408) ? (!(isMe)) : (isMe)) ? 16 : 4),
            bottomRight: Radius.circular((mutOn(4409) ? (!(isMe)) : (isMe)) ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              (mutOn(4410) ? (!(isMe)) : (isMe)) ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.content,
              style: TextStyle(color: (mutOn(4411) ? (!(isMe)) : (isMe)) ? Colors.white : null),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: (mutOn(4412) ? (MainAxisSize.max) : (MainAxisSize.min)),
              children: [
                Text(
                  sentAtText(message.sentAt, isArabic: (mutOn(4413) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))),
                  style: TextStyle(
                    fontSize: 11,
                    color: (mutOn(4414) ? (!(isMe)) : (isMe))
                        ? Colors.white.withOpacity(0.7)
                        : theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                ),
                if ((mutOn(4415) ? (!(isMe)) : (isMe))) ...[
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
    if ((mutOn(4416) ? (!(_isPending)) : (_isPending))) {
      return Icon(Icons.access_time,
          size: 12, color: Colors.white.withOpacity(0.7));
    }
    if ((mutOn(4417) ? (!(message.isRead)) : (message.isRead))) {
      return const Icon(Icons.done_all,
          size: 14, color: Colors.lightBlueAccent);
    }
    return Icon(Icons.check, size: 14, color: Colors.white.withOpacity(0.7));
  }
}
