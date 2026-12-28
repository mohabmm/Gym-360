import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/last_data.dart';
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
    final isArabic = (mutOn(4333) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final conversationsAsync = ref.watch(conversationsProvider);
    final activeConversationId = ref.watch(activeConversationIdProvider);

    // Refresh the conversation list (unread badges, previews) when a new_message
    // push lands while the list is open.
    if (!mutOn(4334)) { ref.listen(incomingChatMessageProvider, (_, __) {
      if (!mutOn(4335)) { ref.invalidate(conversationsProvider); }
    }); }

    if (activeConversationId != null) {
      return _ConversationScreen(
        conversationId: activeConversationId,
        isArabic: isArabic,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4337) ? (!(isArabic)) : (isArabic)) ? 'المحادثات' : 'Chat'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(conversationsProvider),
        child: conversationsAsync.when(
          skipError: ref.watch(keepLastDataProvider),
          data: (conversations) {
            if ((mutOn(4338) ? (!(conversations.isEmpty)) : mutOn(4339) ? (conversations.isNotEmpty) : (conversations.isEmpty))) {
              return EmptyState(
                icon: Icons.chat_outlined,
                title: (mutOn(4340) ? (!(isArabic)) : (isArabic)) ? 'لا توجد محادثات' : 'No conversations',
                subtitle: (mutOn(4341) ? (!(isArabic)) : (isArabic))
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
            message: (mutOn(4342) ? (!(isArabic)) : (isArabic))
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
    final other = (mutOn(4343) ? (conversation.participants.lastWhere(
      (p) => p.userId != myId,
      orElse: () => conversation.participants.isNotEmpty
          ? conversation.participants.first
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )) : (conversation.participants.firstWhere(
      (p) => (mutOn(4344) ? (p.userId == myId) : (p.userId != myId)),
      orElse: () => (mutOn(4345) ? (!(conversation.participants.isNotEmpty)) : mutOn(4346) ? (conversation.participants.isEmpty) : (conversation.participants.isNotEmpty))
          ? (mutOn(4347) ? (conversation.participants.last) : (conversation.participants.first))
          : const ConversationParticipantModel(
              userId: '',
              name: '',
              role: '',
            ),
    )));
    final displayName = (mutOn(4348) ? (!(other.name.isNotEmpty)) : mutOn(4349) ? (other.name.isEmpty) : (other.name.isNotEmpty))
        ? other.name
        : ((mutOn(4350) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Conversation');
    final hasUnread = (mutOn(4351) ? (conversation.unreadCount >= 0) : mutOn(4352) ? (conversation.unreadCount <= 0) : (conversation.unreadCount > 0));

    return ListTile(
      leading: AvatarWidget(
        imageUrl: other.photoUrl,
        name: displayName,
        size: 48,
      ),
      title: Text(
        displayName,
        style: TextStyle(
          fontWeight: (mutOn(4353) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      subtitle: conversation.lastMessage != null
          ? Text(
              conversation.lastMessage!.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: (mutOn(4355) ? (!(hasUnread)) : (hasUnread)) ? FontWeight.w600 : FontWeight.normal,
              ),
            )
          : null,
      trailing: (mutOn(4356) ? (!(hasUnread)) : (hasUnread))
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
        if (!mutOn(4357)) { ref.read(activeConversationIdProvider.notifier).state =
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
    if (!mutOn(4358)) { _realtime = ref.read(chatRealtimeProvider); }
    // Mark messages as read when opening the conversation.
    if (!mutOn(4359)) { _markAsRead(); }
    // Join the SignalR conversation group for live message_received /
    // messages_read events.
    if (!mutOn(4360)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mutOn(4361)) { _realtime?.joinConversation(widget.conversationId); }
      if (!mutOn(4362)) { _readWhatCameSince(); }
    }); }
  }

  /// A chat opened before still holds what it held then: what the coach wrote since the member
  /// went back to the list was marked as read and never shown.
  Future<void> _readWhatCameSince() async {
    final messages = messagesProvider(widget.conversationId);
    if ((mutOn(4363) ? (!mounted && !ref.read(messages).hasValue) : ((mutOn(4364) ? (mounted) : (!mounted)) || (mutOn(4365) ? (ref.read(messages).hasValue) : (!ref.read(messages).hasValue))))) return;
    if (!mutOn(4366)) { await awaitReloads([ref.refresh(messages.future)]); }
    if ((mutOn(4367) ? (!(mounted)) : (mounted))) if (!mutOn(4368)) { _scrollToBottom(); }
  }

  Future<void> _markAsRead() async {
    try {
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4369)) { await repo.markMessagesRead(conversationId: widget.conversationId); }
      if (!mutOn(4370)) { ref.invalidate(conversationsProvider); }
    } catch (_) {
      // Silent fail — marking read is non-critical.
    }
  }

  @override
  void dispose() {
    if (!mutOn(4371)) { _realtime?.leaveConversation(widget.conversationId); }
    if (!mutOn(4372)) { _messageController.dispose(); }
    if (!mutOn(4373)) { _scrollController.dispose(); }
    super.dispose();
  }

  void _scrollToBottom({bool animate = false}) {
    if (!mutOn(4374)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((mutOn(4375) ? (_scrollController.hasClients) : (!_scrollController.hasClients))) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((mutOn(4376) ? (!(animate)) : (animate))) {
        if (!mutOn(4377)) { _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ); }
      } else {
        if (!mutOn(4378)) { _scrollController.jumpTo(target); }
      }
    }); }
  }

  /// Waits for the fresh list, so the optimistic copy is dropped without a flicker. A failure
  /// here is the list's to show: the message was sent, and calling it unsent had it sent twice.
  Future<void> _reloadMessages(ProviderContainer app) async {
    if (!mutOn(4379)) { app
      ..invalidate(messagesProvider(widget.conversationId))
      ..invalidate(conversationsProvider); }
    try {
      if (!mutOn(4380)) { await app.read(messagesProvider(widget.conversationId).future); }
    } catch (_) {}
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if ((mutOn(4381) ? (!(content.isEmpty)) : mutOn(4382) ? (content.isNotEmpty) : (content.isEmpty))) return;

    final app = appOf(context);
    final myId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
    final optimistic = MessageModel(
      id: '$_optimisticPrefix${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: myId,
      content: content,
      sentAt: DateTime.now(),
    );

    if (!mutOn(4383)) { setState(() {
      if (!mutOn(4384)) { _isSending = (mutOn(4385) ? (false) : (true)); }
      if (!mutOn(4386)) { _pending.add(optimistic); }
    }); }
    if (!mutOn(4387)) { _messageController.clear(); }
    if (!mutOn(4388)) { _scrollToBottom(animate: true); }

    try {
      // Sender derived from JWT — server no longer accepts senderId in body.
      final repo = ref.read(communicationRepositoryProvider);
      if (!mutOn(4389)) { await repo.sendMessage(
        conversationId: widget.conversationId,
        draft: MessageDraft(content),
      ); }
      if (!mutOn(4390)) { await _reloadMessages(app); }
      if ((mutOn(4391) ? (mounted) : (!mounted))) return;
      if (!mutOn(4392)) { setState(() => _pending.removeWhere((m) => (mutOn(4393) ? (m.id != optimistic.id) : (m.id == optimistic.id)))); }
      if (!mutOn(4394)) { _scrollToBottom(animate: true); }
    } catch (_) {
      if ((mutOn(4395) ? (mounted) : (!mounted))) return;
      if (!mutOn(4396)) { setState(() {
        if (!mutOn(4397)) { _pending.removeWhere((m) => (mutOn(4398) ? (m.id != optimistic.id) : (m.id == optimistic.id))); }
        // What they started to write meanwhile stays, under the one that did not go.
        if (!mutOn(4399)) { _messageController.text = [content, _messageController.text].where((t) => (mutOn(4400) ? (t.isEmpty) : (t.isNotEmpty))).join('\n'); }
      }); }
      final isArabic = (mutOn(4401) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
      if (!mutOn(4402)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(4403) ? (!(isArabic)) : (isArabic))
            ? 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.'
            : 'Could not send the message. Please try again.'),
      )); }
    } finally {
      if ((mutOn(4404) ? (!(mounted)) : (mounted))) if (!mutOn(4405)) { setState(() => _isSending = (mutOn(4406) ? (true) : (false))); }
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
    if (!mutOn(4407)) { ref.listen(incomingChatMessageProvider, (_, next) {
      // A SignalR stream event can land while this screen is being disposed;
      // touching `ref` after that throws "Cannot use ref after the widget was
      // disposed". Bail if we are no longer mounted.
      if ((mutOn(4408) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4409) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4411) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4412)) { ref.invalidate(messagesProvider(widget.conversationId)); }
      if (!mutOn(4413)) { _markAsRead(); }
      if (!mutOn(4414)) { _scrollToBottom(animate: true); }
    }); }

    // Counterpart read our messages — refetch so ✓ flips to ✓✓ live.
    if (!mutOn(4415)) { ref.listen(chatMessagesReadProvider, (_, next) {
      if ((mutOn(4416) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(4417) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(4419) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(4420)) { ref.invalidate(messagesProvider(widget.conversationId)); }
    }); }
    final counterpartName = conversationsAsync.maybeWhen(
      data: (conversations) {
        ConversationModel? convo;
        for (final c in conversations) {
          if ((mutOn(4421) ? (c.id != widget.conversationId) : (c.id == widget.conversationId))) {
            if (!mutOn(4422)) { convo = c; }
            break;
          }
        }
        if (convo == null) return '';
        final others =
            convo.participants.where((p) => (mutOn(4424) ? (p.userId == myId) : (p.userId != myId))).toList();
        if ((mutOn(4425) ? (!(others.isNotEmpty)) : mutOn(4426) ? (others.isEmpty) : (others.isNotEmpty))) return (mutOn(4427) ? (others.last) : (others.first)).name;
        return (mutOn(4428) ? (!(convo.participants.isNotEmpty)) : mutOn(4429) ? (convo.participants.isEmpty) : (convo.participants.isNotEmpty))
            ? (mutOn(4430) ? (convo.participants.last) : (convo.participants.first)).name
            : '';
      },
      orElse: () => '',
    );
    final titleText = (mutOn(4431) ? (!(counterpartName.isNotEmpty)) : mutOn(4432) ? (counterpartName.isEmpty) : (counterpartName.isNotEmpty))
        ? counterpartName
        : ((mutOn(4433) ? (!(isArabic)) : (isArabic)) ? 'المحادثة' : 'Chat');

    // System back / swipe pops the whole chat route. Treat it like the AppBar
    // back button (return to the list) so the next visit, or a new-message
    // notification, does not reopen this conversation.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if ((mutOn(4434) ? (didPop) : (!didPop))) {
          if (!mutOn(4435)) { ref.read(activeConversationIdProvider.notifier).state = null; }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titleText),
          leading: BackButton(
            onPressed: () {
              if (!mutOn(4436)) { ref.read(activeConversationIdProvider.notifier).state = null; }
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
                  skipError: ref.watch(keepLastDataProvider),
                  data: (serverMessages) {
                    final messages = [...serverMessages, ..._pending]
                      ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

                    if ((mutOn(4437) ? (!(messages.isEmpty)) : mutOn(4438) ? (messages.isNotEmpty) : (messages.isEmpty))) {
                      return EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title:
                            (mutOn(4439) ? (!(isArabic)) : (isArabic)) ? 'لا توجد رسائل بعد' : 'No messages yet',
                        subtitle: (mutOn(4440) ? (!(isArabic)) : (isArabic))
                            ? 'ابدأ المحادثة مع مدربك'
                            : 'Start the conversation with your trainer',
                      );
                    }

                    if ((mutOn(4441) ? (_didInitialScroll) : (!_didInitialScroll))) {
                      if (!mutOn(4442)) { _didInitialScroll = (mutOn(4443) ? (false) : (true)); }
                      if (!mutOn(4444)) { _scrollToBottom(); }
                    }

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isMe = (mutOn(4445) ? (msg.senderId != myId) : (msg.senderId == myId));
                        return _MessageBubble(message: msg, isMe: isMe);
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => AppErrorWidget(
                    message: (mutOn(4446) ? (!(isArabic)) : (isArabic))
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
                              (mutOn(4447) ? (!(isArabic)) : (isArabic)) ? 'اكتب رسالتك...' : 'Type a message...',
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
                      onPressed: (mutOn(4448) ? (!(_isSending)) : (_isSending)) ? null : _sendMessage,
                      tooltip: (mutOn(4449) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send',
                      icon: (mutOn(4450) ? (!(_isSending)) : (_isSending))
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : Icon(Icons.send,
                              semanticLabel: (mutOn(4451) ? (!(isArabic)) : (isArabic)) ? 'إرسال' : 'Send'),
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

  bool get _isPending => (mutOn(4452) ? (message.id.endsWith(_optimisticPrefix)) : (message.id.startsWith(_optimisticPrefix)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: (mutOn(4453) ? (!(isMe)) : (isMe)) ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.7,
        ),
        decoration: BoxDecoration(
          color: (mutOn(4454) ? (!(isMe)) : (isMe))
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceVariant,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular((mutOn(4455) ? (!(isMe)) : (isMe)) ? 16 : 4),
            bottomRight: Radius.circular((mutOn(4456) ? (!(isMe)) : (isMe)) ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              (mutOn(4457) ? (!(isMe)) : (isMe)) ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.content,
              style: TextStyle(color: (mutOn(4458) ? (!(isMe)) : (isMe)) ? Colors.white : null),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: (mutOn(4459) ? (MainAxisSize.max) : (MainAxisSize.min)),
              children: [
                Text(
                  sentAtText(message.sentAt, isArabic: (mutOn(4460) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))),
                  style: TextStyle(
                    fontSize: 11,
                    color: (mutOn(4461) ? (!(isMe)) : (isMe))
                        ? Colors.white.withOpacity(0.7)
                        : theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                ),
                if ((mutOn(4462) ? (!(isMe)) : (isMe))) ...[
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
    if ((mutOn(4463) ? (!(_isPending)) : (_isPending))) {
      return Icon(Icons.access_time,
          size: 12, color: Colors.white.withOpacity(0.7));
    }
    if ((mutOn(4464) ? (!(message.isRead)) : (message.isRead))) {
      return const Icon(Icons.done_all,
          size: 14, color: Colors.lightBlueAccent);
    }
    return Icon(Icons.check, size: 14, color: Colors.white.withOpacity(0.7));
  }
}
