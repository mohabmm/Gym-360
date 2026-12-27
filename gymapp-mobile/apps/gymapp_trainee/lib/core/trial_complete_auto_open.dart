import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../features/scheduling/presentation/widgets/pt_conversion_widgets.dart';
import 'providers.dart';
import 'router.dart';

/// Opens the trial-complete screen by itself once, the first time the member's free trial shows
/// as finished (no paid package yet). Afterwards it is reached from the strip and the cards.
final trialCompleteAutoOpenProvider = Provider.autoDispose<void>((ref) {
  final router = ref.watch(routerProvider);
  // With nobody signed in there is no trial, and the last member's packages must not be held on to.
  if (ref.watch(authProvider.select((auth) => auth.valueOrNull?.user)) == null) return;
  ref.listen<SessionPackageModel?>(finishedTrialProvider, (_, trial) {
    if (trial == null) return;
    if ((mutOn(3950) ? (ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)) : (!ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest)))) return;
    final userId = ref.read(authProvider).valueOrNull?.user?.id;
    if (userId == null || (mutOn(3953) ? (Hive.isBoxOpen(StorageKeys.settingsBox)) : (!Hive.isBoxOpen(StorageKeys.settingsBox)))) return;
    final box = Hive.box(StorageKeys.settingsBox);
    final key = StorageKeys.trialCompleteSeenFor(userId);
    if ((mutOn(3954) ? (box.get(key) != trial.id) : (box.get(key) == trial.id))) return;
    if (!mutOn(3955)) { box.put(key, trial.id); }
    if (!mutOn(3956)) { router.push(AppRoutes.trialComplete); }
  }, fireImmediately: (mutOn(3957) ? (false) : (true)));
});
