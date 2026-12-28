import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether a screen may go on showing what it last loaded when a reload fails
/// (`.when(skipError: ref.watch(keepLastDataProvider), …)`): coming back to the app, or a push
/// arriving, with no signal must not turn a good screen into an error screen.
///
/// A provider remembers its last value through every reload, also after another member signs in,
/// so this turns off once a second member has used the app since it was opened (a failed load
/// would otherwise show the first member's data) and stays off until the app is restarted.
final keepLastDataProvider = StateProvider<bool>((ref) => true);

/// True from the moment a member is signed out until the next one signs in.
final nobodySignedInProvider = StateProvider<bool>((ref) => false);

/// True for the moment the app lets go of the old gym's data, when the member's gym changed while
/// it was open: the shell shows a spinner instead of any page.
final startingOverProvider = StateProvider<bool>((ref) => false);

extension KeptForMember on AutoDisposeRef<Object?> {
  /// Keeps what a provider loaded for as long as the same member is signed in, so a screen shows
  /// it at once when they come back to it, and lets go of it when they sign out.
  ///
  /// Reloading is not enough there: a provider remembers its last value until the new one
  /// arrives, and the next member on the phone was shown the last one's sessions left while
  /// their own were loading, and for good when the load failed.
  ///
  /// A load that failed with nothing to show is not kept: the page asks again when it is opened
  /// again, instead of standing on its error until "try again" is pressed.
  void keepForMember() {
    if (read(nobodySignedInProvider)) return;
    final kept = keepAlive();
    listenSelf((_, now) => now is AsyncError && !now.hasValue ? kept.close() : null);
    listen<bool>(nobodySignedInProvider, (_, nobody) => nobody ? kept.close() : null);
  }
}
