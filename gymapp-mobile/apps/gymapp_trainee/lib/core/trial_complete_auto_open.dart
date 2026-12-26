import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../features/scheduling/presentation/widgets/pt_conversion_widgets.dart';
import 'providers.dart';
import 'router.dart';

/// Opens the trial-complete screen by itself once, the first time the member's free trial shows
/// as finished (no paid package yet). Afterwards it is reached from the strip and the cards.
final trialCompleteAutoOpenProvider = Provider<void>((ref) {
  final router = ref.watch(routerProvider);
  ref.listen<SessionPackageModel?>(finishedTrialProvider, (_, trial) {
    if (trial == null) return;
    if ((mutOn(4150) ? (ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)) : (!ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)))) return;
    final userId = ref.read(authProvider).valueOrNull?.user?.id;
    if (userId == null || (mutOn(4153) ? (Hive.isBoxOpen(StorageKeys.settingsBox)) : (!Hive.isBoxOpen(StorageKeys.settingsBox)))) return;
    final box = Hive.box(StorageKeys.settingsBox);
    final key = StorageKeys.trialCompleteSeenFor(userId);
    if ((mutOn(4154) ? (box.get(key) != trial.id) : (box.get(key) == trial.id))) return;
    if (!mutOn(4155)) { box.put(key, trial.id); }
    if (!mutOn(4156)) { router.push(AppRoutes.trialComplete); }
  }, fireImmediately: (mutOn(4157) ? (false) : (true)));
});
