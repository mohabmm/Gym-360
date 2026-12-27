import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive/hive.dart';

OfflineOperation _checkIn(String id, {required Duration ago}) => OfflineOperation(
      id: id,
      method: 'POST',
      path: '/gyms/g1/check-ins',
      body: {'method': 'MemberNumber', 'memberNumber': '10$id'},
      timestamp: DateTime.now().subtract(ago),
      resourceId: 'g1',
      resourceType: 'check_in',
    );

void main() {
  late Directory dir;
  late OfflineQueueService queue;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('offline_queue');
    Hive.init(dir.path);
    queue = OfflineQueueService();
    await queue.initialize();
  });
  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  List<String> waiting() => queue.getPendingOperations().map((o) => o.id).toList();

  test('check-ins kept offline come back whole, oldest first, also after the app is closed', () async {
    await queue.enqueue(_checkIn('2', ago: const Duration(minutes: 5)));
    await queue.enqueue(_checkIn('1', ago: const Duration(hours: 2)));
    await Hive.close();

    queue = OfflineQueueService();
    await queue.initialize();

    expect(waiting(), ['1', '2']);
    final first = queue.getPendingOperations().first;
    expect((first.method, first.path, first.resourceId, first.resourceType), ('POST', '/gyms/g1/check-ins', 'g1', 'check_in'));
    expect(first.body, {'method': 'MemberNumber', 'memberNumber': '101'});
  });

  test('one that was sent leaves the queue, the others stay', () async {
    for (final id in ['1', '2', '3']) {
      await queue.enqueue(_checkIn(id, ago: Duration(minutes: 10 - int.parse(id))));
    }

    await queue.removeOperation('2');
    await queue.removeOperation('nobody');

    expect(waiting(), ['1', '3']);
  });

  test('after a week a check-in is no longer sent, and is thrown away at the next start', () async {
    await queue.enqueue(_checkIn('old', ago: const Duration(days: 7, minutes: 1)));
    await queue.enqueue(_checkIn('older', ago: const Duration(days: 9)));
    await queue.enqueue(_checkIn('fresh', ago: const Duration(days: 6, hours: 23)));
    expect(waiting(), ['fresh']);

    await queue.initialize();

    expect(Hive.box(StorageKeys.offlineQueueBox).values.map((v) => (v as Map)['id']), ['fresh']);
  });

  test('a full queue drops its oldest to take the newest', () async {
    final box = Hive.box(StorageKeys.offlineQueueBox);
    await box.addAll([
      for (var i = 0; i < AppConstants.maxOfflineQueueItems; i++)
        _checkIn('$i', ago: Duration(minutes: AppConstants.maxOfflineQueueItems - i)).toJson(),
    ]);

    await queue.enqueue(_checkIn('newest', ago: Duration.zero));

    expect(box.length, AppConstants.maxOfflineQueueItems);
    expect((waiting().first, waiting().last), ('1', 'newest'));
  });
}
