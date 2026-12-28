import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../support/fake_hub_server.dart';

class _Storage extends SecureStorageService {
  String? token = 'token-at-start';
  bool unreadable = false;

  @override
  Future<String?> read(SecureStorageKey key) async =>
      unreadable ? throw StateError('stored token cannot be decrypted') : token;
}

const _quick = KeepTrying([0, 20]);

void main() {
  late FakeHubServer server;
  late _Storage storage;

  setUp(() async {
    server = await FakeHubServer.start();
    storage = _Storage();
  });
  tearDown(() => server.stop());

  group('chat', () {
    late ChatRealtime chat;
    late List<Map<String, dynamic>> messages;

    setUp(() {
      chat = ChatRealtime(retry: _quick);
      messages = [];
      chat.onMessageReceived.listen(messages.add);
    });
    tearDown(() => chat.dispose());

    Future<void> connect() => chat.connect(
        ApiClient(baseUrl: server.url, storage: storage, enableLogging: false), 'token-at-start');

    test('a new message and a read tick arrive live on the open conversation', () async {
      final reads = <Map<String, dynamic>>[];
      chat.onMessagesRead.listen(reads.add);
      await chat.joinConversation('c1'); // the screen opened before the connection was up

      await connect();
      server
        ..send('message_received', [{'conversationId': 'c1', 'content': 'اهلا'}])
        ..send('messages_read', [{'conversationId': 'c1'}])
        ..send('message_received', []);
      await eventually(() => messages.isNotEmpty && reads.isNotEmpty, 'both events');

      expect(server.connections, [('/hubs/chat/negotiate', 'Bearer token-at-start')]);
      expect(server.calls, ['JoinConversation c1']);
      expect(messages, [{'conversationId': 'c1', 'content': 'اهلا'}]);
      expect(reads, [{'conversationId': 'c1'}]);
    });

    test('leaving the conversation is told to the server, and it is not joined again', () async {
      await connect();
      await chat.joinConversation('c1');
      await chat.leaveConversation('c1');
      await server.dropEveryone();
      await eventually(() => server.connections.length == 2 && server.connected == 1, 'back again');
      await eventually(() => messages.isNotEmpty, 'the reload after the gap');

      expect(server.calls, ['JoinConversation c1', 'LeaveConversation c1']);
    });

    // After a network drop the server had forgotten the open chat: the ticks never turned again,
    // and what was sent during the drop showed only after leaving the chat.
    test('after a network drop the open chat is joined again and its messages are loaded again', () async {
      await connect();
      await chat.joinConversation('c1');
      storage.token = 'token-after-refresh';

      await server.dropEveryone();
      await eventually(() => server.calls.length == 2 && messages.isNotEmpty, 'the chat is live again');

      expect(server.calls, ['JoinConversation c1', 'JoinConversation c1']);
      expect(messages, [<String, dynamic>{}], reason: 'no conversation named: every listener loads again');
      expect(server.connections.last.$2, 'Bearer token-after-refresh', reason: 'the token is renewed every hour');
    });

    // The connection gave up after 47 seconds with no network, until the app was restarted.
    test('it keeps trying however long the network is gone', () async {
      await connect();
      server.refuse = 8;

      await server.dropEveryone();
      await eventually(() => server.connections.length == 2, 'connected again');

      expect(server.refused, 8);
    });

    // Opening the app with no network left chat dead for the whole session.
    test('it connects later when the app was opened with no network', () async {
      server.refuse = 3;
      await chat.joinConversation('c1');

      await connect();
      expect(server.connected, 0);
      await eventually(() => server.calls.isNotEmpty && messages.isNotEmpty, 'joined at last');

      expect(server.calls, ['JoinConversation c1']);
    });

    test('a second connect asks for no second connection', () async {
      await connect();
      await connect();

      expect(server.connections, hasLength(1));
    });

    test('signing out closes the connection and stops trying', () async {
      server.refuse = 1;
      await connect();

      chat.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(server.connections, isEmpty);
      expect(server.connected, 0);
    });

    test('signing out closes an open connection', () async {
      await connect();
      expect(server.connected, 1);

      chat.dispose();
      await eventually(() => server.connected == 0, 'closed');
    });

    test('a stored token that cannot be read falls back to the one the session started with', () async {
      storage.unreadable = true;
      await connect();

      expect(server.connections.single.$2, 'Bearer token-at-start');
    });
  });

  group('gym colours', () {
    BrandingHubService hub() => BrandingHubService(
        accessToken: 'token-at-start', readAccessToken: storage.getAccessToken, baseUrl: '${server.url}/api/v1/', retry: _quick);

    test('a change of the gym\'s colours reaches the member, also after a network drop', () async {
      var changes = 0;
      final branding = hub()..onBrandingUpdated = (_) => changes++;
      addTearDown(branding.disconnect);
      await branding.connect();
      await branding.subscribeToGym('g1');
      server.send('branding_updated', [{'gymId': 'g1'}]);
      await eventually(() => changes == 1, 'the first change');

      await server.dropEveryone();
      await eventually(() => server.calls.length == 2, 'subscribed again');
      server.send('branding_updated', [{'gymId': 'g1'}]);
      await eventually(() => changes == 2, 'the second change');

      expect(server.connections.first.$1, '/hubs/config/negotiate');
      expect(server.calls, ['SubscribeToGym g1', 'SubscribeToGym g1']);
    });

    test('the gym is subscribed to even when the first connect failed', () async {
      server.refuse = 1;
      final branding = hub();
      addTearDown(branding.disconnect);
      await branding.connect();
      await branding.subscribeToGym('g1');
      await eventually(() => server.calls.isNotEmpty, 'subscribed');

      expect(server.calls, ['SubscribeToGym g1']);
    });
  });
}
