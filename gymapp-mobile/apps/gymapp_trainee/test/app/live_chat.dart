import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The live line of the chat: the test sends what the coach's side would.
class LiveChat extends Fake implements ChatRealtime {
  final _received = StreamController<Map<String, dynamic>>.broadcast();
  final _read = StreamController<Map<String, dynamic>>.broadcast();

  /// The conversations the app listens to now.
  final joined = <String>{};

  @override
  late final Stream<Map<String, dynamic>> onMessageReceived = _received.stream;
  @override
  late final Stream<Map<String, dynamic>> onMessagesRead = _read.stream;
  @override
  Future<void> joinConversation(String conversationId) async => joined.add(conversationId);
  @override
  Future<void> leaveConversation(String conversationId) async => joined.remove(conversationId);

  void messageIn(String conversationId) => _received.add({'conversationId': conversationId});
  void readIn(String conversationId) => _read.add({'conversationId': conversationId});
}
