import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether a screen may go on showing what it last loaded when a reload fails
/// (`.when(skipError: ref.watch(keepLastDataProvider), …)`): coming back to the app, or a push
/// arriving, with no signal must not turn a good screen into an error screen.
///
/// A provider remembers its last value through every reload, also after another member signs in,
/// so this turns off once a second member has used the app since it was opened (a failed load
/// would otherwise show the first member's data) and stays off until the app is restarted.
final keepLastDataProvider = StateProvider<bool>((ref) => (mutOn(3982) ? (false) : (true)));
