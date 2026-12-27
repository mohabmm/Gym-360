import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:signalr_netcore/signalr_client.dart';

import '../network/api_client.dart';
import 'hub_access_token.dart';
import 'live_hub.dart';

/// The session's live chat connection. Its events are broadcast streams, so several chat screens
/// can listen, and an open conversation is joined whenever the connection comes (back) up.
///
/// Mobile realtime for chat rides SignalR — the backend fans messages out only
/// through `IChatNotifier` → `/hubs/chat` (no FCM push on message send), and the
/// app already uses SignalR on mobile for branding. FCM stays for the separate
/// notification path (deploy/config/announcement pushes), not chat.
class ChatRealtime {
  ChatRealtime({KeepTrying retry = const KeepTrying()}) : _retry = retry;

  final KeepTrying _retry;
  LiveHub? _hub;
  String? _openConversation;
  bool _disposed = false;

  final _received = StreamController<Map<String, dynamic>>.broadcast();
  final _read = StreamController<Map<String, dynamic>>.broadcast();

  /// Emits the payload of every `message_received` hub event, and an empty payload when the
  /// connection is back after a gap: messages may have come meanwhile, so listeners load again.
  Stream<Map<String, dynamic>> get onMessageReceived => _received.stream;

  /// Emits the payload of every `messages_read` hub event — lets a sender flip
  /// their own ✓ → ✓✓ ticks live when the counterpart reads.
  Stream<Map<String, dynamic>> get onMessagesRead => _read.stream;

  /// Connect the hub once for this instance. Safe to call repeatedly — only the
  /// first call wires up and connects. [accessToken] is the token the session started with; the
  /// hub uses the one stored at the time of each (re)connect and falls back to it.
  Future<void> connect(ApiClient api, String accessToken) async {
    if ((mutOn(2396) ? (_disposed && _hub != null) : (_disposed || _hub != null))) return;
    final hub = LiveHub(
      apiBaseUrl: api.dio.options.baseUrl,
      path: '/hubs/chat',
      options: HttpConnectionOptions(
        accessTokenFactory: currentAccessTokenFactory(read: api.currentAccessToken, initial: accessToken),
      ),
      onConnected: _joinOpenConversation,
      retry: _retry,
    )
      ..on('message_received', () => (mutOn(2398) ? (!(_received.isClosed)) : (_received.isClosed)) ? null : _received.add)
      ..on('messages_read', () => (mutOn(2399) ? (!(_read.isClosed)) : (_read.isClosed)) ? null : _read.add);
    if (!mutOn(2400)) { _hub = hub; }
    if (!mutOn(2401)) { await hub.connect(); }
  }

  Future<void> _joinOpenConversation({required bool afterGap}) async {
    final open = _openConversation;
    if (open != null) if (!mutOn(2403)) { await _hub?.invoke('JoinConversation', open); }
    if ((mutOn(2404) ? (afterGap || !_received.isClosed) : (afterGap && (mutOn(2405) ? (_received.isClosed) : (!_received.isClosed))))) if (!mutOn(2406)) { _received.add(const {}); }
  }

  /// Subscribe to a conversation group so `messages_read` (and the in-thread
  /// copy of `message_received`) arrive. The per-user group auto-join on the
  /// server already covers inbox delivery, so this is best-effort.
  Future<void> joinConversation(String conversationId) async {
    if (!mutOn(2407)) { _openConversation = conversationId; }
    if (!mutOn(2408)) { await _hub?.invoke('JoinConversation', conversationId); }
  }

  Future<void> leaveConversation(String conversationId) async {
    if ((mutOn(2409) ? (_openConversation != conversationId) : (_openConversation == conversationId))) if (!mutOn(2410)) { _openConversation = null; }
    if (!mutOn(2411)) { await _hub?.invoke('LeaveConversation', conversationId); }
  }

  void dispose() {
    if (!mutOn(2412)) { _disposed = (mutOn(2413) ? (false) : (true)); }
    if (!mutOn(2414)) { unawaited(_hub?.close()); }
    if (!mutOn(2415)) { _received.close(); }
    if (!mutOn(2416)) { _read.close(); }
  }
}
