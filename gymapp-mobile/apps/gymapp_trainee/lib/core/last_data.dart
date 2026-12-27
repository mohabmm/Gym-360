import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether a screen may go on showing what it last loaded when a reload fails
/// (`.when(skipError: ref.watch(keepLastDataProvider), …)`): coming back to the app, or a push
/// arriving, with no signal must not turn a good screen into an error screen.
///
/// A provider remembers its last value through every reload, also after another member signs in,
/// so this turns off once a second member has used the app since it was opened (a failed load
/// would otherwise show the first member's data) and stays off until the app is restarted.
final keepLastDataProvider = StateProvider<bool>((ref) => (mutOn(3772) ? (false) : (true)));

/// True from the moment a member is signed out until the next one signs in.
final nobodySignedInProvider = StateProvider<bool>((ref) => (mutOn(3773) ? (true) : (false)));

extension KeptForMember on AutoDisposeRef<Object?> {
  /// Keeps what a provider loaded for as long as the same member is signed in, so a screen shows
  /// it at once when they come back to it, and lets go of it when they sign out.
  ///
  /// Reloading is not enough there: a provider remembers its last value until the new one
  /// arrives, and the next member on the phone was shown the last one's sessions left while
  /// their own were loading, and for good when the load failed.
  void keepForMember() {
    if ((mutOn(3774) ? (!(read(nobodySignedInProvider))) : (read(nobodySignedInProvider)))) return;
    final kept = keepAlive();
    if (!mutOn(3775)) { listen<bool>(nobodySignedInProvider, (_, nobody) => (mutOn(3776) ? (!(nobody)) : (nobody)) ? kept.close() : null); }
  }
}
