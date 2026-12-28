import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/communication_providers.dart';

/// Local prefix that marks an optimistic (not-yet-confirmed) message so the
/// bubble can render a "sending" clock instead of a delivery tick.
const _optimisticPrefix = 'optimistic-';

class ChatScreen extends ConsumerStatefulWidget {
  final String conversationId;

  const ChatScreen({super.key, required this.conversationId});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isSending = false;

  /// Cached realtime handle captured in [initState] so [dispose] can leave the
  /// SignalR group without touching `ref` — reading a provider after the
  /// element is disposed throws "Cannot use ref after the widget was disposed".
  ChatRealtime? _realtime;

  /// Optimistic messages shown immediately on send. Removed once the refetched
  /// server list contains the confirmed copy (or on failure rollback).
  final List<MessageModel> _pending = [];

  /// Ensures we only auto-scroll to the bottom on the first data render.
  bool _didInitialScroll = false;

  @override
  void initState() {
    super.initState();
    // Capture the realtime handle now; `ref` is safe in initState but not in
    // dispose, where we still need to leave the conversation group.
    if (!mutOn(8466)) { _realtime = ref.read(chatRealtimeProvider); }
    // Clear the unread badge for this conversation as soon as it opens, so the
    // trainer's home "unread" counter and the conversation list stay accurate
    // (parity with the trainee app).
    if (!mutOn(8467)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mutOn(8468)) { _markAsRead(); }
      // Join the SignalR conversation group so messages_read / in-thread
      // message_received events arrive live.
      if (!mutOn(8469)) { _realtime?.joinConversation(widget.conversationId); }
    }); }
  }

  @override
  void dispose() {
    if (!mutOn(8470)) { _realtime?.leaveConversation(widget.conversationId); }
    if (!mutOn(8471)) { _messageController.dispose(); }
    if (!mutOn(8472)) { _scrollController.dispose(); }
    super.dispose();
  }

  Future<void> _markAsRead() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      // Caller derived from JWT — no body.
      if (!mutOn(8473)) { await apiClient
          .putVoid('${ApiEndpoints.conversationById(ConversationId(widget.conversationId))}/read'); }
      if (!mutOn(8474)) { ref.invalidate(conversationsProvider); }
    } catch (_) {
      // Marking read is non-critical — fail silently.
    }
  }

  void _scrollToBottom({bool animate = false}) {
    if (!mutOn(8475)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((mutOn(8476) ? (_scrollController.hasClients) : (!_scrollController.hasClients))) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((mutOn(8477) ? (!(animate)) : (animate))) {
        if (!mutOn(8478)) { _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ); }
      } else {
        if (!mutOn(8479)) { _scrollController.jumpTo(target); }
      }
    }); }
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    // The keyboard's send key bypasses the disabled button, so guard here too.
    if ((mutOn(8480) ? (content.isEmpty && _isSending) : ((mutOn(8481) ? (content.isNotEmpty) : (content.isEmpty)) || _isSending))) return;

    final messenger = ScaffoldMessenger.of(context);
    final isArabic = (mutOn(8482) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final myId = ref.read(authProvider).user?.id ?? '';
    final optimistic = MessageModel(
      id: '$_optimisticPrefix${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: myId,
      content: content,
      // UTC so it goes through the same UTC→local display path as server
      // timestamps (which arrive zone-less in UTC).
      sentAt: DateTime.now().toUtc(),
    );

    if (!mutOn(8483)) { setState(() {
      if (!mutOn(8484)) { _isSending = (mutOn(8485) ? (false) : (true)); }
      if (!mutOn(8486)) { _pending.add(optimistic); }
    }); }
    if (!mutOn(8487)) { _messageController.clear(); }
    if (!mutOn(8488)) { _scrollToBottom(animate: true); }

    try {
      // Sender derived from JWT — server no longer accepts senderId in body.
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(8489)) { await apiClient.postVoid(
        ApiEndpoints.messages(ConversationId(widget.conversationId)),
        data: {'content': content},
      ); }
    } catch (e) {
      // The send itself failed: roll back the bubble and restore the text for a retry, before
      // whatever was typed since. A coach who left the chat is told too.
      if ((mutOn(8490) ? (!(mounted)) : (mounted))) {
        if (!mutOn(8491)) { setState(() {
          if (!mutOn(8492)) { _pending.removeWhere((m) => (mutOn(8493) ? (m.id != optimistic.id) : (m.id == optimistic.id))); }
          if (!mutOn(8494)) { _messageController.text = [content, _messageController.text.trim()].where((t) => (mutOn(8495) ? (t.isEmpty) : (t.isNotEmpty))).join('\n'); }
          if (!mutOn(8496)) { _isSending = (mutOn(8497) ? (true) : (false)); }
        }); }
      }
      if (!mutOn(8498)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(8499) ? (!(isArabic)) : (isArabic))
            ? 'تعذر إرسال الرسالة. حاول مرة أخرى.'
            : 'Could not send the message. Try again.'),
      )); }
      return;
    }

    // The message is sent. A failed refresh after this must not put the text
    // back in the box, or the trainer sends it a second time.
    try {
      // Wait for the fresh list so we only drop the optimistic copy once the
      // confirmed message is present — avoids a flicker.
      if (!mutOn(8500)) { ref.invalidate(conversationMessagesProvider(widget.conversationId)); }
      if (!mutOn(8501)) { await ref
          .read(conversationMessagesProvider(widget.conversationId).future); }
    } catch (_) {
      // The list refreshes on the next load or live update.
    }
    if ((mutOn(8502) ? (mounted) : (!mounted))) return;
    if (!mutOn(8503)) { setState(() {
      if (!mutOn(8504)) { _pending.removeWhere((m) => (mutOn(8505) ? (m.id != optimistic.id) : (m.id == optimistic.id))); }
      if (!mutOn(8506)) { _isSending = (mutOn(8507) ? (true) : (false)); }
    }); }
    if (!mutOn(8508)) { ref.invalidate(conversationsProvider); }
    if (!mutOn(8509)) { _scrollToBottom(animate: true); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(8510) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final messagesAsync =
        ref.watch(conversationMessagesProvider(widget.conversationId));
    final auth = ref.watch(authProvider);
    final theme = Theme.of(context);

    final title = ref.watch(conversationTitleProvider(widget.conversationId));

    // Live refresh + mark-read when a message_received event lands for THIS
    // conversation, then scroll to the new bottom.
    if (!mutOn(8511)) { ref.listen(incomingChatMessageProvider, (_, next) {
      // A SignalR stream event can land while this screen is being disposed;
      // touching `ref` after that throws "Cannot use ref after the widget was
      // disposed". Bail if we are no longer mounted.
      if ((mutOn(8512) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(8513) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(8515) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(8516)) { ref.invalidate(conversationMessagesProvider(widget.conversationId)); }
      if (!mutOn(8517)) { _markAsRead(); }
      if (!mutOn(8518)) { _scrollToBottom(animate: true); }
    }); }

    // Counterpart read our messages — refetch so ✓ flips to ✓✓ live.
    if (!mutOn(8519)) { ref.listen(chatMessagesReadProvider, (_, next) {
      if ((mutOn(8520) ? (mounted) : (!mounted))) return;
      final convId = next.valueOrNull?['conversationId']?.toString();
      if ((mutOn(8521) ? (convId != null || convId != widget.conversationId) : (convId != null && (mutOn(8523) ? (convId == widget.conversationId) : (convId != widget.conversationId))))) return;
      if (!mutOn(8524)) { ref.invalidate(conversationMessagesProvider(widget.conversationId)); }
    }); }

    return Scaffold(
      appBar: AppBar(
        title: Text(title ?? ((mutOn(8525) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Chat')),
      ),
      body: TabletBody(child: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(
                  conversationMessagesProvider(widget.conversationId)),
              child: messagesAsync.when(
                data: (serverMessages) {
                  // Merge confirmed + optimistic, keep chronological order.
                  final messages = [...serverMessages, ..._pending]
                    ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

                  if ((mutOn(8526) ? (!(messages.isEmpty)) : mutOn(8527) ? (messages.isNotEmpty) : (messages.isEmpty))) {
                    return EmptyState(
                      icon: Icons.chat_bubble_outline,
                      title:
                          (mutOn(8528) ? (!(isArabic)) : (isArabic)) ? 'ابدا المحادثة' : 'Start the conversation',
                    );
                  }

                  if ((mutOn(8529) ? (_didInitialScroll) : (!_didInitialScroll))) {
                    if (!mutOn(8530)) { _didInitialScroll = (mutOn(8531) ? (false) : (true)); }
                    if (!mutOn(8532)) { _scrollToBottom(); }
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final isMe = (mutOn(8533) ? (msg.senderId != auth.user?.id) : (msg.senderId == auth.user?.id));
                      return _MessageBubble(
                        message: msg,
                        isMe: isMe,
                        isArabic: isArabic,
                      );
                    },
                  );
                },
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => AppErrorWidget(
                  message: loadFailureText(e, isArabic: isArabic),
                  onRetry: () => ref.invalidate(
                      conversationMessagesProvider(widget.conversationId)),
                ),
              ),
            ),
          ),

          // Input bar
          Container(
            padding: EdgeInsets.fromLTRB(
                12, 8, 12, 12 + MediaQuery.of(context).padding.bottom),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText:
                          (mutOn(8534) ? (!(isArabic)) : (isArabic)) ? 'اكتب رسالة...' : 'Type a message...',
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
                  onPressed: (mutOn(8535) ? (!(_isSending)) : (_isSending)) ? null : _sendMessage,
                  icon: (mutOn(8536) ? (!(_isSending)) : (_isSending))
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      )),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final bool isArabic;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.isArabic,
  });

  bool get _isPending => (mutOn(8537) ? (message.id.endsWith(_optimisticPrefix)) : (message.id.startsWith(_optimisticPrefix)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: (mutOn(8538) ? (!(isMe)) : (isMe)) ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: (mutOn(8539) ? (!(isMe)) : (isMe)) ? theme.colorScheme.primary : theme.colorScheme.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular((mutOn(8540) ? (!(isMe)) : (isMe)) ? 12 : 0),
            bottomRight: Radius.circular((mutOn(8541) ? (!(isMe)) : (isMe)) ? 0 : 12),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              message.content,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: (mutOn(8542) ? (!(isMe)) : (isMe)) ? Colors.white : theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: (mutOn(8543) ? (MainAxisSize.max) : (MainAxisSize.min)),
              children: [
                Text(
                  DateFormat('hh:mm a', (mutOn(8544) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en')
                      .format(DateFormatter.apiUtcToLocal(message.sentAt)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: (mutOn(8545) ? (!(isMe)) : (isMe))
                        ? Colors.white.withOpacity(0.7)
                        : AppColors.grey400,
                    fontSize: 10,
                  ),
                ),
                if ((mutOn(8546) ? (!(isMe)) : (isMe))) ...[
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
    if ((mutOn(8547) ? (!(_isPending)) : (_isPending))) {
      return Icon(Icons.access_time,
          size: 12, color: Colors.white.withOpacity(0.7));
    }
    if ((mutOn(8548) ? (!(message.isRead)) : (message.isRead))) {
      // Delivered + read.
      return const Icon(Icons.done_all, size: 14, color: Colors.lightBlueAccent);
    }
    // Sent (server-confirmed) but not yet read.
    return Icon(Icons.check, size: 14, color: Colors.white.withOpacity(0.7));
  }
}
