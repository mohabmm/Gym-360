import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../features/membership/presentation/providers/membership_providers.dart';

/// The gym's own subscription is stopped: the server refuses the member's packages with
/// GYM_SUSPENDED. The app then says so on the whole screen instead of an error on every one.
/// It goes away by itself once the packages load again (coming back to the app reloads them).
final gymSuspendedProvider = Provider.autoDispose<bool>((ref) => ref.watch(allPackagesProvider).error is GymSuspendedException);
