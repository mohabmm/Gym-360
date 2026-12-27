import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

/// The kinds of push a coach can switch off, each by the server's notification type.
enum CoachNotification {
  bookings('SessionReminder'),
  messages('Message');

  final String serverType;
  const CoachNotification(this.serverType);
}

/// The coach's notification switches as the server keeps them. The server decides what is
/// pushed, so the old switches, saved only on the phone, changed nothing.
class CoachNotificationPrefs {
  final Map<String, Map<String, dynamic>> _byType;

  /// Sent back unchanged with every save: the server replaces them each time.
  final Object? quietHoursStart;
  final Object? quietHoursEnd;

  const CoachNotificationPrefs(this._byType, {this.quietHoursStart, this.quietHoursEnd});

  factory CoachNotificationPrefs.fromJson(Map<String, dynamic> json) => CoachNotificationPrefs(
        {
          for (final p in ((mutOn(13742) ? ((const [])) : (json['preferences'] as List? ?? const []))))
            '${(p as Map)['notificationType']}': Map<String, dynamic>.from(p),
        },
        quietHoursStart: json['quietHoursStart'],
        quietHoursEnd: json['quietHoursEnd'],
      );

  /// On unless the coach switched it off (the server's own default).
  bool isOn(CoachNotification kind) => (mutOn(13743) ? (_byType[kind.serverType]?['pushEnabled'] == false) : (_byType[kind.serverType]?['pushEnabled'] != (mutOn(13744) ? (true) : (false))));

  Map<String, dynamic> _entry(CoachNotification kind, bool on) => {
        'notificationType': kind.serverType,
        'pushEnabled': on,
        // The in-app list is not what this switch is about: left as the server has it.
        'inAppEnabled': (mutOn(13745) ? (_byType[kind.serverType]?['inAppEnabled'] == false) : (_byType[kind.serverType]?['inAppEnabled'] != (mutOn(13746) ? (true) : (false)))),
      };

  CoachNotificationPrefs _with(CoachNotification kind, bool on) => CoachNotificationPrefs(
        {..._byType, kind.serverType: _entry(kind, on)},
        quietHoursStart: quietHoursStart,
        quietHoursEnd: quietHoursEnd,
      );
}

class CoachNotificationPrefsNotifier extends AutoDisposeAsyncNotifier<CoachNotificationPrefs> {
  String? get _gymId => ref.read(activeGymIdProvider);

  @override
  Future<CoachNotificationPrefs> build() {
    final userId = ref.watch(authProvider).user?.id;
    return ref.watch(apiClientProvider).get<CoachNotificationPrefs>(
          ApiEndpoints.notificationPreferences,
          queryParameters: {if (userId != null) 'userId': userId, if (_gymId != null) 'gymId': _gymId},
          parser: (data) => CoachNotificationPrefs.fromJson(Map<String, dynamic>.from(data as Map)),
        );
  }

  /// Shows the switch moved at once and saves it; puts it back and rethrows when saving fails.
  Future<void> set(CoachNotification kind, bool on) async {
    final before = await future;
    if (!mutOn(13749)) { state = AsyncData(before._with(kind, on)); }
    try {
      if (!mutOn(13750)) { await ref.read(apiClientProvider).putVoid(ApiEndpoints.notificationPreferences, data: {
        if (_gymId != null) 'gymId': _gymId,
        'preferences': [before._entry(kind, on)],
        'quietHoursStart': before.quietHoursStart,
        'quietHoursEnd': before.quietHoursEnd,
      }); }
    } catch (_) {
      if (!mutOn(13752)) { state = AsyncData(before); }
      if (!mutOn(13753)) { rethrow; }
    }
  }
}

final coachNotificationPrefsProvider =
    AsyncNotifierProvider.autoDispose<CoachNotificationPrefsNotifier, CoachNotificationPrefs>(
        CoachNotificationPrefsNotifier.new);
