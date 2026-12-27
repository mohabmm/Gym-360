import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import '../network/api_client.dart';
import 'chat_service.dart';

/// Session-scoped wrapper around [ChatService]'s SignalR hub that re-exposes the
/// hub callbacks as broadcast streams (so multiple chat screens can listen) and
/// survives the connect race (join requests issued before the hub finishes
/// connecting are replayed once connected).
///
/// Mobile realtime for chat rides SignalR — the backend fans messages out only
/// through `IChatNotifier` → `/hubs/chat` (no FCM push on message send), and the
/// app already uses SignalR on mobile for branding. FCM stays for the separate
/// notification path (deploy/config/announcement pushes), not chat.
class ChatRealtime {
  ChatService? _svc;
  String? _pendingJoin;
  bool _connected = false;
  bool _disposed = false;

  final _received = StreamController<Map<String, dynamic>>.broadcast();
  final _read = StreamController<Map<String, dynamic>>.broadcast();
  final _created = StreamController<Map<String, dynamic>>.broadcast();

  /// Emits the payload of every `message_received` hub event.
  Stream<Map<String, dynamic>> get onMessageReceived => _received.stream;

  /// Emits the payload of every `messages_read` hub event — lets a sender flip
  /// their own ✓ → ✓✓ ticks live when the counterpart reads.
  Stream<Map<String, dynamic>> get onMessagesRead => _read.stream;

  /// Emits the payload of every `conversation_created` hub event.
  Stream<Map<String, dynamic>> get onConversationCreated => _created.stream;

  /// Connect the hub once for this instance. Safe to call repeatedly — only the
  /// first call wires up and connects.
  Future<void> connect(ApiClient api, String accessToken) async {
    if ((mutOn(2445) ? (_disposed && _svc != null) : (_disposed || _svc != null))) return;
    final svc = ChatService(api, accessToken: accessToken);
    if (!mutOn(2447)) { svc.onMessageReceived = (d) {
      if ((mutOn(2448) ? (_received.isClosed) : (!_received.isClosed))) if (!mutOn(2449)) { _received.add(d); }
    }; }
    if (!mutOn(2450)) { svc.onMessagesRead = (d) {
      if ((mutOn(2451) ? (_read.isClosed) : (!_read.isClosed))) if (!mutOn(2452)) { _read.add(d); }
    }; }
    if (!mutOn(2453)) { svc.onConversationCreated = (d) {
      if ((mutOn(2454) ? (_created.isClosed) : (!_created.isClosed))) if (!mutOn(2455)) { _created.add(d); }
    }; }
    if (!mutOn(2456)) { _svc = svc; }

    if (!mutOn(2457)) { await svc.connectHub(); }
    if ((mutOn(2458) ? (!(_disposed)) : (_disposed))) {
      if (!mutOn(2459)) { await svc.disconnect(); }
      return;
    }
    if (!mutOn(2460)) { _connected = (mutOn(2461) ? (false) : (true)); }
    // Replay a join requested before the connection was ready.
    final pending = _pendingJoin;
    if (pending != null) if (!mutOn(2463)) { await svc.joinConversation(pending); }
  }

  /// Subscribe to a conversation group so `messages_read` (and the in-thread
  /// copy of `message_received`) arrive. The per-user group auto-join on the
  /// server already covers inbox delivery, so this is best-effort.
  Future<void> joinConversation(String conversationId) async {
    if (!mutOn(2464)) { _pendingJoin = conversationId; }
    if ((mutOn(2465) ? (!(_connected)) : (_connected))) if (!mutOn(2466)) { await _svc?.joinConversation(conversationId); }
  }

  Future<void> leaveConversation(String conversationId) async {
    if ((mutOn(2467) ? (_pendingJoin != conversationId) : (_pendingJoin == conversationId))) if (!mutOn(2468)) { _pendingJoin = null; }
    if ((mutOn(2469) ? (!(_connected)) : (_connected))) if (!mutOn(2470)) { await _svc?.leaveConversation(conversationId); }
  }

  void dispose() {
    if (!mutOn(2471)) { _disposed = (mutOn(2472) ? (false) : (true)); }
    if (!mutOn(2473)) { _svc?.disconnect(); }
    if (!mutOn(2474)) { _received.close(); }
    if (!mutOn(2475)) { _read.close(); }
    if (!mutOn(2476)) { _created.close(); }
  }
}
