import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../constants/storage_keys.dart';

/// The people who skipped "choose a new password" on this phone (or browser), kept after a
/// sign-out too, so the screen comes once. It counts only while the server lets them skip.
class NewPasswordSkips extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    try {
      final kept = Hive.box(StorageKeys.settingsBox).get(StorageKeys.newPasswordSkipped);
      return kept is List ? kept.whereType<String>().toSet() : {};
    } catch (_) {
      return {}; // The box is not open: ask again.
    }
  }

  Future<void> add(String userId) async {
    state = {...state, userId};
    try {
      await Hive.box(StorageKeys.settingsBox).put(StorageKeys.newPasswordSkipped, state.toList());
    } catch (_) {
      // Not kept: they are asked once more the next time.
    }
  }
}

final newPasswordSkipsProvider = NotifierProvider<NewPasswordSkips, Set<String>>(NewPasswordSkips.new);
