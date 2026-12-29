import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

/// What the gym told this person, the latest first.
final noticesProvider = FutureProvider.autoDispose<List<NotificationModel>>((ref) async {
  if (ref.watch(authProvider).valueOrNull?.user == null) return const [];
  return ref.watch(apiClientProvider).get<List<NotificationModel>>(
        ApiEndpoints.notifications,
        queryParameters: {'page': 1, 'pageSize': 50},
        parser: (data) => [
          for (final row in _rows(data)) NotificationModel.fromJson(Map<String, dynamic>.from(row as Map)),
        ],
      );
});

List<dynamic> _rows(dynamic data) => switch (data) {
      final List<dynamic> rows => rows,
      {'items': final List<dynamic> rows} => rows,
      _ => const [],
    };

/// How many of them were not opened yet: the number on the bell.
final unreadNoticesProvider = FutureProvider.autoDispose<int>((ref) async {
  if (ref.watch(authProvider).valueOrNull?.user == null) return 0;
  return ref.watch(apiClientProvider).get<int>(
        ApiEndpoints.notificationsUnreadCount,
        parser: (data) => switch (data) {
          final int count => count,
          {'unreadNotifications': final int count} => count,
          {'count': final int count} => count,
          _ => 0,
        },
      );
});

/// Marks one notice as read, or all of them without [id], then reads the list and the count again.
Future<void> markNoticesRead(ProviderContainer container, [String? id]) async {
  try {
    await container.read(apiClientProvider).putVoid(
        id == null ? ApiEndpoints.notificationsReadAll : ApiEndpoints.notificationMarkRead(NotificationId(id)));
  } catch (_) {
    // It stays marked as new, which is all that a failure changes.
  }
  container
    ..invalidate(noticesProvider)
    ..invalidate(unreadNoticesProvider);
}
