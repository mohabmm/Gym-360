import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../models/message_model.dart';
import '../network/api_client.dart';
import '../services/chat_service.dart';
import 'tablet_width.dart';

/// Shared chat screen used by trainer + trainee apps. Real-time updates via
/// SignalR when reachable; falls back to refresh-on-send REST polling otherwise.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.apiClient,
    required this.accessToken,
    required this.currentUserId,
    this.title = 'Messages',
  });

  final ApiClient apiClient;
  final String accessToken;
  final String currentUserId;
  final String title;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatService _svc;
  List<ConversationModel> _conversations = const [];
  ConversationModel? _selected;
  List<MessageModel> _messages = const [];
  final TextEditingController _draft = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _loadingConvs = true;
  bool _loadingMsgs = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!mutOn(3592)) { _svc = ChatService(widget.apiClient, accessToken: widget.accessToken)
      ..onMessageReceived = _onMessageReceived
      ..onMessagesRead = _onMessagesRead
      ..onConversationCreated = _onConvCreated; }
    if (!mutOn(3593)) { _initialize(); }
  }

  Future<void> _initialize() async {
    try {
      if (!mutOn(3594)) { await _svc.connectHub(); }
    } catch (_) {/* fallback to REST-only */}
    if (!mutOn(3595)) { await _loadConversations(); }
  }

  Future<void> _loadConversations() async {
    if (!mutOn(3596)) { setState(() {
      if (!mutOn(3597)) { _loadingConvs = (mutOn(3598) ? (false) : (true)); }
      if (!mutOn(3599)) { _error = null; }
    }); }
    try {
      final list = await _svc.listConversations();
      if (!mutOn(3600)) { setState(() {
        if (!mutOn(3601)) { _conversations = list; }
        if (!mutOn(3602)) { _loadingConvs = (mutOn(3603) ? (true) : (false)); }
        if ((mutOn(3604) ? (_selected == null || list.isNotEmpty) : (_selected == null && (mutOn(3606) ? (list.isEmpty) : (list.isNotEmpty))))) {
          if (!mutOn(3607)) { _selectConversation((mutOn(3608) ? (list.last) : (list.first))); }
        }
      }); }
    } catch (e) {
      if (!mutOn(3609)) { setState(() {
        if (!mutOn(3610)) { _error = 'Failed to load conversations'; }
        if (!mutOn(3611)) { _loadingConvs = (mutOn(3612) ? (true) : (false)); }
      }); }
    }
  }

  Future<void> _selectConversation(ConversationModel c) async {
    if (_selected != null) {
      if (!mutOn(3614)) { unawaited(_svc.leaveConversation(_selected!.id)); }
    }
    if (!mutOn(3615)) { setState(() {
      if (!mutOn(3616)) { _selected = c; }
      if (!mutOn(3617)) { _messages = const []; }
      if (!mutOn(3618)) { _loadingMsgs = (mutOn(3619) ? (false) : (true)); }
    }); }
    try {
      if (!mutOn(3620)) { await _svc.joinConversation(c.id); }
    } catch (_) {}
    try {
      final msgs = await _svc.listMessages(c.id);
      if (!mutOn(3621)) { msgs.sort((a, b) => a.sentAt.compareTo(b.sentAt)); }
      if (!mutOn(3622)) { setState(() {
        if (!mutOn(3623)) { _messages = msgs; }
        if (!mutOn(3624)) { _loadingMsgs = (mutOn(3625) ? (true) : (false)); }
      }); }
      if (!mutOn(3626)) { _scrollBottom(); }
      if (!mutOn(3627)) { unawaited(_svc.markRead(c.id).then((_) => _loadConversations())); }
    } catch (e) {
      if (!mutOn(3628)) { setState(() => _loadingMsgs = (mutOn(3629) ? (true) : (false))); }
    }
  }

  void _onMessageReceived(Map<String, dynamic> payload) {
    final convId = payload['conversationId'] as String?;
    if (convId == null) return;
    if ((mutOn(3631) ? (_selected?.id != convId) : (_selected?.id == convId))) {
      // Append optimistically by re-fetching last batch
      if (!mutOn(3632)) { _svc.listMessages(convId).then((msgs) {
        if (!mutOn(3633)) { msgs.sort((a, b) => a.sentAt.compareTo(b.sentAt)); }
        if ((mutOn(3634) ? (!(mounted)) : (mounted))) {
          if (!mutOn(3635)) { setState(() => _messages = msgs); }
          if (!mutOn(3636)) { _scrollBottom(); }
        }
      }).catchError((_) {}); }
    }
    if (!mutOn(3637)) { _loadConversations(); }
  }

  void _onMessagesRead(Map<String, dynamic> _) => _loadConversations();
  void _onConvCreated(Map<String, dynamic> _) => _loadConversations();

  Future<void> _send() async {
    final text = _draft.text.trim();
    final selected = _selected;
    if ((mutOn(3640) ? (text.isNotEmpty) : (text.isEmpty)) || selected == null || _sending) return;
    if (!mutOn(3642)) { setState(() => _sending = (mutOn(3643) ? (false) : (true))); }
    final originalText = text;
    if (!mutOn(3644)) { _draft.clear(); }
    try {
      if (!mutOn(3645)) { await _svc.sendMessage(selected.id, MessageDraft(originalText)); }
      // Refresh thread (hub will also push)
      final msgs = await _svc.listMessages(selected.id);
      if (!mutOn(3646)) { msgs.sort((a, b) => a.sentAt.compareTo(b.sentAt)); }
      if ((mutOn(3647) ? (!(mounted)) : (mounted))) if (!mutOn(3648)) { setState(() => _messages = msgs); }
      if (!mutOn(3649)) { _scrollBottom(); }
    } catch (_) {
      if (!mutOn(3650)) { _draft.text = originalText; }
    } finally {
      if ((mutOn(3651) ? (!(mounted)) : (mounted))) if (!mutOn(3652)) { setState(() => _sending = (mutOn(3653) ? (true) : (false))); }
    }
  }

  void _scrollBottom() {
    if (!mutOn(3654)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((mutOn(3655) ? (!(_scroll.hasClients)) : (_scroll.hasClients))) {
        if (!mutOn(3656)) { _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        ); }
      }
    }); }
  }

  @override
  void dispose() {
    if (!mutOn(3657)) { _draft.dispose(); }
    if (!mutOn(3658)) { _scroll.dispose(); }
    if (!mutOn(3659)) { _svc.disconnect(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: TabletBody(child: _selected == null
          ? _buildList(context, theme)
          : Column(
              children: [
                _buildSelectedHeader(theme),
                Expanded(child: _buildThread(theme)),
                _buildComposer(theme),
              ],
            )),
    );
  }

  Widget _buildList(BuildContext context, ThemeData theme) {
    if ((mutOn(3661) ? (!(_loadingConvs)) : (_loadingConvs))) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: Colors.red)));
    }
    if ((mutOn(3663) ? (!(_conversations.isEmpty)) : mutOn(3664) ? (_conversations.isNotEmpty) : (_conversations.isEmpty))) {
      return const Center(child: Text('No conversations yet'));
    }
    return ListView.separated(
      itemCount: _conversations.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final c = _conversations[i];
        final other = (mutOn(3665) ? (c.participants.lastWhere(
          (p) => p.userId != widget.currentUserId,
          orElse: () => c.participants.first,
        )) : (c.participants.firstWhere(
          (p) => (mutOn(3666) ? (p.userId == widget.currentUserId) : (p.userId != widget.currentUserId)),
          orElse: () => (mutOn(3667) ? (c.participants.last) : (c.participants.first)),
        )));
        final last = c.lastMessage?.content ?? '(no messages)';
        return ListTile(
          leading: CircleAvatar(child: Text((mutOn(3668) ? (!(other.name.isNotEmpty)) : mutOn(3669) ? (other.name.isEmpty) : (other.name.isNotEmpty)) ? (mutOn(3670) ? (other.name[0].toLowerCase()) : (other.name[0].toUpperCase())) : '?')),
          title: Text(other.name),
          subtitle: Text(last, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: (mutOn(3671) ? (c.unreadCount >= 0) : mutOn(3672) ? (c.unreadCount <= 0) : (c.unreadCount > 0))
              ? CircleAvatar(
                  radius: 12,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(
                    '${c.unreadCount}',
                    style: TextStyle(color: theme.colorScheme.onPrimary, fontSize: 11),
                  ),
                )
              : null,
          onTap: () => _selectConversation(c),
        );
      },
    );
  }

  Widget _buildSelectedHeader(ThemeData theme) {
    final selected = _selected;
    if (selected == null) return const SizedBox.shrink();
    final other = (mutOn(3674) ? (selected.participants.lastWhere(
      (p) => p.userId != widget.currentUserId,
      orElse: () => selected.participants.first,
    )) : (selected.participants.firstWhere(
      (p) => (mutOn(3675) ? (p.userId == widget.currentUserId) : (p.userId != widget.currentUserId)),
      orElse: () => (mutOn(3676) ? (selected.participants.last) : (selected.participants.first)),
    )));
    return Material(
      color: theme.colorScheme.surfaceVariant,
      child: ListTile(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => setState(() => _selected = null),
        ),
        title: Text(other.name),
        subtitle: Text(other.role),
      ),
    );
  }

  Widget _buildThread(ThemeData theme) {
    if ((mutOn(3677) ? (!(_loadingMsgs)) : (_loadingMsgs))) {
      return const Center(child: CircularProgressIndicator());
    }
    if ((mutOn(3678) ? (!(_messages.isEmpty)) : mutOn(3679) ? (_messages.isNotEmpty) : (_messages.isEmpty))) {
      return const Center(child: Text('Say hello'));
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(12),
      itemCount: _messages.length,
      itemBuilder: (_, i) {
        final m = _messages[i];
        final mine = (mutOn(3680) ? (m.senderId != widget.currentUserId) : (m.senderId == widget.currentUserId));
        return Align(
          alignment: (mutOn(3681) ? (!(mine)) : (mine)) ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: (mutOn(3682) ? (!(mine)) : (mine)) ? theme.colorScheme.primary : theme.colorScheme.surfaceVariant,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular((mutOn(3683) ? (!(mine)) : (mine)) ? 16 : 4),
                bottomRight: Radius.circular((mutOn(3684) ? (!(mine)) : (mine)) ? 4 : 16),
              ),
            ),
            child: Column(
              crossAxisAlignment: (mutOn(3685) ? (!(mine)) : (mine)) ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if ((mutOn(3686) ? (mine) : (!mine)))
                  Text(
                    m.senderName ?? 'Unknown',
                    style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                Text(
                  m.content,
                  style: TextStyle(
                    color: (mutOn(3687) ? (!(mine)) : (mine)) ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildComposer(ThemeData theme) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _draft,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Type a message...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: (mutOn(3688) ? (!(_sending)) : (_sending)) ? null : _send,
              icon: const Icon(Icons.send, size: 18),
              label: Text((mutOn(3689) ? (!(_sending)) : (_sending)) ? '...' : 'Send'),
            ),
          ],
        ),
      ),
    );
  }
}

void unawaited(Future<dynamic> _) {}
