import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:logger/logger.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../constants/api_endpoints.dart';
import '../models/message_model.dart';
import '../network/api_base_url.dart';
import '../network/api_client.dart';
import '../types/entity_ids.dart';
import 'chat_requests.dart';
import 'hub_access_token.dart';

export 'chat_requests.dart';

typedef MessageReceivedHandler = void Function(Map<String, dynamic> payload);
typedef MessagesReadHandler = void Function(Map<String, dynamic> payload);
typedef ConversationCreatedHandler = void Function(Map<String, dynamic> payload);

/// Cross-app chat client. REST methods for list/load/send/read; SignalR hub for
/// real-time message_received / messages_read / conversation_created events.
///
/// Usage:
///   final svc = ChatService(api, accessToken: token);
///   await svc.connectHub();
///   svc.onMessageReceived = (msg) { ... };
///   await svc.joinConversation(conversationId);
class ChatService {
  ChatService(this._api, {required this.accessToken});

  final ApiClient _api;

  /// The token the session started with. The hub connects with the token stored at the time
  /// of each (re)connect; this one is only the fallback when none can be read.
  final String accessToken;
  final Logger _log = Logger();

  HubConnection? _hub;

  MessageReceivedHandler? onMessageReceived;
  MessagesReadHandler? onMessagesRead;
  ConversationCreatedHandler? onConversationCreated;

  // ---------- REST ----------

  Future<List<ConversationModel>> listConversations({int page = 1, int pageSize = 50}) async {
    final res = await _api.dio.get(
      ApiEndpoints.conversations,
      queryParameters: {'page': page, 'pageSize': pageSize},
    );
    return _pageItems(res, ConversationModel.fromJson);
  }

  Future<List<MessageModel>> listMessages(String conversationId, {int page = 1, int pageSize = 100}) async {
    final res = await _api.dio.get(
      ApiEndpoints.messages(ConversationId(conversationId)),
      queryParameters: {'page': page, 'pageSize': pageSize},
    );
    return _pageItems(res, MessageModel.fromJson);
  }

  /// Unwraps `{ data: { items: [...] } }` into typed models.
  List<T> _pageItems<T>(
    Response<dynamic> res,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    final items = (res.data?['data']?['items'] as List?) ?? const [];
    return items
        .whereType<Map>()
        .map((m) => fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<String> createOrGetConversation(ConversationParticipants participants) async {
    final res = await _api.dio.post(
      ApiEndpoints.conversations,
      data: participants.toJson(),
    );
    final id = res.data?['data'];
    if (id is String) return id;
    throw DioException(
      requestOptions: res.requestOptions,
      error: 'Unexpected response shape from createOrGetConversation',
    );
  }

  Future<String> sendMessage(String conversationId, MessageDraft draft) async {
    final res = await _api.dio.post(
      ApiEndpoints.messages(ConversationId(conversationId)),
      data: draft.toJson(),
    );
    return res.data?['data'] as String;
  }

  Future<void> markRead(String conversationId) async {
    if (!mutOn(2482)) { await _api.dio.put('${ApiEndpoints.conversations}/$conversationId/read'); }
  }

  // ---------- SignalR ----------

  String get _hubUrl {
    final base = ApiBaseUrl.resolve();
    final root = base.replaceAll(RegExp(r'/api/v\d+/?$'), '');
    return '$root/hubs/chat';
  }

  @visibleForTesting
  HttpConnectionOptions get connectionOptions => HttpConnectionOptions(
        accessTokenFactory: currentAccessTokenFactory(read: _api.currentAccessToken, initial: accessToken),
      );

  Future<void> connectHub() async {
    if ((mutOn(2483) ? (!(_isConnected(_hub))) : (_isConnected(_hub)))) return;

    final hub = HubConnectionBuilder()
        .withUrl(_hubUrl, options: connectionOptions)
        .withAutomaticReconnect(retryDelays: [(mutOn(2484) ? (1) : (0)), (mutOn(2485) ? (2001) : (2000)), (mutOn(2486) ? (5001) : (5000)), (mutOn(2487) ? (10001) : (10000)), (mutOn(2488) ? (30001) : (30000))])
        .build();

    if (!mutOn(2489)) { _bindHandlers(hub); }

    try {
      if (!mutOn(2490)) { await hub.start(); }
      if (!mutOn(2491)) { _hub = hub; }
    } catch (e, st) {
      _log.w('ChatService: hub.start failed', error: e, stackTrace: st);
      if (!mutOn(2492)) { _hub = null; }
    }
  }

  Future<void> joinConversation(String conversationId) async {
    final hub = _connectedHub;
    if (hub == null) return;
    try {
      if (!mutOn(2494)) { await hub.invoke('JoinConversation', args: [conversationId]); }
    } catch (e) {
      _log.w('JoinConversation failed: $e');
    }
  }

  Future<void> leaveConversation(String conversationId) async {
    final hub = _connectedHub;
    if (hub == null) return;
    try {
      if (!mutOn(2496)) { await hub.invoke('LeaveConversation', args: [conversationId]); }
    } catch (e) {
      _log.w('LeaveConversation failed: $e');
    }
  }

  Future<void> disconnect() async {
    try {
      if (!mutOn(2497)) { await _hub?.stop(); }
    } catch (_) {}
    if (!mutOn(2498)) { _hub = null; }
  }

  HubConnection? get _connectedHub => (mutOn(2499) ? (!(_isConnected(_hub))) : (_isConnected(_hub))) ? _hub : null;

  static bool _isConnected(HubConnection? hub) =>
      hub != null && (mutOn(2502) ? (hub.state != HubConnectionState.Connected) : (hub.state == HubConnectionState.Connected));

  void _bindHandlers(HubConnection hub) {
    if (!mutOn(2503)) { hub.on('message_received', _forward(() => onMessageReceived)); }
    if (!mutOn(2504)) { hub.on('messages_read', _forward(() => onMessagesRead)); }
    if (!mutOn(2505)) { hub.on('conversation_created', _forward(() => onConversationCreated)); }
  }

  /// Forwards the event's first map argument to the handler current at
  /// dispatch time (handlers may be (re)assigned after [connectHub]).
  MethodInvocationFunc _forward(
    void Function(Map<String, dynamic> payload)? Function() handler,
  ) {
    return (args) {
      final data = _firstArg(args);
      if (data != null) if (!mutOn(2507)) { handler()?.call(data); }
    };
  }

  Map<String, dynamic>? _firstArg(List<Object?>? args) {
    if (args == null || (mutOn(2510) ? (args.isNotEmpty) : (args.isEmpty))) return null;
    final first = args.first;
    if (first is Map) return Map<String, dynamic>.from(first);
    return null;
  }
}
