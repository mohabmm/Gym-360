import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/data/coach_package.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../phone/phone_harness.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/test_api_client.dart';

/// What the client's page loads: this coach's own running package (not the first package in the
/// list, which could be another coach's) and every session with the client (not only the month
/// the server answers with when no dates are asked).
Map<String, dynamic> _package(String id, {String trainerId = kTrainerId, int total = 10, int left = 7}) => {
      ...Samples.sessionPackage(),
      'id': id,
      'name': 'Sessions $total',
      'trainerId': trainerId,
      'totalSessions': total,
      'remainingSessions': left,
      'usedSessions': total - left,
    };

Map<String, dynamic> _session(String id, String at) => {...Samples.session(id: id), 'scheduledAt': at};

late Directory dir;
late TestApiClient t;

/// The app of the signed-in coach ([kTrainerId]).
Future<ProviderContainer> signedIn() async {
  final container = ProviderContainer(overrides: [
    secureStorageProvider.overrideWithValue(t.storage),
    apiClientProvider.overrideWithValue(t.apiClient),
    featureFlagServiceProvider.overrideWithValue(PtFlags()),
    clockProvider.overrideWithValue(() => DateTime(2026, 12, 26, 10)),
  ]);
  addTearDown(container.dispose);
  container.read(authProvider);
  for (var i = 0; i < 200 && container.read(authProvider).status == AuthStatus.initial; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return container;
}

/// The client's page data.
Future<ClientDetailData> load() async => (await signedIn()).read(clientDetailProvider(kClientId).future);

void main() {
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('client_page_data');
    Hive.init(dir.path);
    await Hive.openBox<dynamic>(StorageKeys.userBox);
    t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok(Samples.trainerUser()));
    t.adapter.onGet(ApiEndpoints.gymMemberById(kGym, kClientMember), respond: (_) => t.adapter.ok(Samples.clientUser()));
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });
  _activePackageTests();
  _sessionsTabTests();
}

void _activePackageTests() {
  group('the active package card', () {
    Future<CoachPackage?> loadWith(List<Map<String, dynamic>> packages) async {
      t.adapter.onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok(packages));
      final container = await signedIn();
      final shown = container.listen(clientPackageProvider(kClientId), (_, __) {});
      await container.read(allClientPackagesProvider.future);
      return shown.read().requireValue;
    }

    test("shows this coach's package, never another coach's that comes first", () async {
      final running = await loadWith([_package('theirs', trainerId: 'trainer-2', total: 20, left: 18), _package('mine')]);
      expect((running?.package.id, running?.package.remainingSessions, running?.count), ('mine', 7, 1));
    });

    test('adds up what is left across the running packages with this coach', () async {
      final running = await loadWith([
        _package('mine-1', total: 10, left: 2),
        _package('theirs', trainerId: 'trainer-2', total: 20, left: 18),
        _package('mine-2', total: 12, left: 12),
        _package('mine-finished', total: 8, left: 0),
      ]);
      final shown = running!.package;
      expect((shown.remainingSessions, shown.totalSessions, shown.usedSessions), (14, 22, 8));
      expect(running.count, 2);
    });

    test('is not shown when the coach has nothing running with the client', () async {
      final running = await loadWith([_package('theirs', trainerId: 'trainer-2'), _package('mine-finished', left: 0)]);
      expect(running, isNull);
    });
  });
}

void _sessionsTabTests() {
  group('the sessions tab', () {
    test('asks for the whole history, not the one month the server answers by default', () async {
      t.adapter.onGet(ApiEndpoints.sessions, respond: (_) => t.adapter.ok(const <dynamic>[]));
      await load();
      final asked = t.requestWhere(method: 'GET', path: ApiEndpoints.sessions);
      expect((asked.q('from'), asked.q('to'), asked.q('memberId')), ('2021-12-26', '2027-12-26', kClientId));
    });

    test('reads every page and lists the newest session first', () async {
      const pages = {
        '1': ['2025-01-10T09:00:00.000Z', '2025-06-10T09:00:00.000Z'],
        '2': ['2026-03-10T09:00:00.000Z', '2026-12-20T09:00:00.000Z'],
      };
      t.adapter.onGet(ApiEndpoints.sessions, respond: (request) {
        final page = request.q('page')!;
        return t.adapter.ok({
          'items': [for (final at in pages[page]!) _session('s-$at', at)],
          'page': int.parse(page),
          'pageSize': 100,
          'totalCount': 4,
          'totalPages': 2,
        });
      });

      final data = await load();

      expect(data.sessions.map((s) => s.scheduledAt.toUtc().toIso8601String().substring(0, 10)),
          ['2026-12-20', '2026-03-10', '2025-06-10', '2025-01-10']);
    });
  });
}
