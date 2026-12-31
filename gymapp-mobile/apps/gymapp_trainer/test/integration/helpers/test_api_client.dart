import 'package:gymapp_core/gymapp_core.dart';

import '../../../../../packages/gymapp_core/test/support/test_net.dart';
import 'fake_secure_storage.dart';
import 'mock_http_adapter.dart';

const String kTrainerId = 'trainer-1';
const String kGymId = 'gym-1';
const String kClientId = 'client-1';

/// Typed forms of the ids above, for the [ApiEndpoints] path builders.
const kTrainer = TrainerId(kTrainerId);
const kGym = GymId(kGymId);
const kClient = ClientId(kClientId);

/// [kClientId] as addressed by the gym-staff `/members/{memberId}` routes.
const kClientMember = MemberId(kClientId);

const String kAccessToken = 'test-jwt';

class TestApiClient {
  TestApiClient({
    required this.apiClient,
    required this.adapter,
    required this.storage,
    required this.net,
    required this.monitor,
  });

  final ApiClient apiClient;
  final MockHttpAdapter adapter;
  final FakeSecureStorage storage;

  /// The phone's network, whole until a test cuts it, and the app's own watch over it.
  final TestNet net;
  final NetMonitor monitor;

  /// The app started once more on the same phone: a new client and a new watch, over what is stored, answered and
  /// recorded already.
  factory TestApiClient.on({required TestNet net, required MockHttpAdapter adapter, required FakeSecureStorage storage, required String baseUrl}) {
    final monitor = NetMonitor(net);
    final client = ApiClient(baseUrl: baseUrl, storage: storage, enableLogging: false, net: monitor);
    client.dio.httpClientAdapter = ThroughNet(net, adapter);
    return TestApiClient(apiClient: client, adapter: adapter, storage: storage, net: net, monitor: monitor);
  }

  TestApiClient startedAgain() => TestApiClient.on(net: net, adapter: adapter, storage: storage, baseUrl: apiClient.dio.options.baseUrl);

  /// Shortcut for the single recorded request when a test expects exactly one.
  RecordedRequest get onlyRequest {
    if (adapter.recorded.length != 1) {
      throw StateError(
        'Expected exactly 1 HTTP request, got ${adapter.recorded.length}: '
        '${adapter.recorded}',
      );
    }
    return adapter.recorded.single;
  }

  /// Every request sent with [method] to [path], in order.
  List<RecordedRequest> sent(String method, String path) =>
      [for (final r in adapter.recorded) if (r.method == method && r.path == path) r];

  /// Returns the first recorded request matching a method+path. Fails if none.
  RecordedRequest requestWhere({String? method, String? path}) {
    return adapter.recorded.firstWhere(
      (r) =>
          (method == null || r.method == method.toUpperCase()) &&
          (path == null || r.path == path),
      orElse: () => throw StateError(
        'No recorded request matched method=$method path=$path.\n'
        'Recorded: ${adapter.recorded}',
      ),
    );
  }
}

/// Credentials + gym context seeded into [FakeSecureStorage].
class TestSession {
  const TestSession({
    this.accessToken = kAccessToken,
    this.refreshToken = 'test-refresh',
    this.userId = kTrainerId,
    this.gymId = kGymId,
  });

  /// No tokens, user or gym — for flows that run before authentication.
  static const anonymous =
      TestSession(accessToken: '', refreshToken: '', userId: '', gymId: '');

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String gymId;
}

/// Builds an [ApiClient] with the real interceptor stack (auth, gym-id, error)
/// wired up, pointed at a [MockHttpAdapter].
///
/// Seeds in-memory secure storage with trainer-context values so every request
/// carries `Authorization: Bearer ...` + `X-Gym-Id: ...` headers the BE expects.
TestApiClient buildTestApiClient({
  TestSession session = const TestSession(),
  String baseUrl = 'https://test.api.gymapp.local',
}) {
  final storage = FakeSecureStorage({
    SecureStorageKey.accessToken: session.accessToken,
    SecureStorageKey.refreshToken: session.refreshToken,
    SecureStorageKey.userId: session.userId,
    SecureStorageKey.currentGymId: session.gymId,
    SecureStorageKey.userRole: 'Trainer',
  });
  return TestApiClient.on(net: TestNet(), adapter: MockHttpAdapter(), storage: storage, baseUrl: baseUrl);
}
