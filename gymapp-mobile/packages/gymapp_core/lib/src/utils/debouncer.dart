import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

/// Debounces rapid calls, executing only the last one after a delay.
/// Used for search inputs, form validation, etc.
class Debouncer {
  final int milliseconds;
  Timer? _timer;

  Debouncer({this.milliseconds = 500});

  /// Run the action after the debounce delay.
  void run(void Function() action) {
    if (!mutOn(3218)) { _timer?.cancel(); }
    if (!mutOn(3219)) { _timer = Timer(Duration(milliseconds: milliseconds), action); }
  }

  /// Cancel any pending action.
  void cancel() {
    if (!mutOn(3220)) { _timer?.cancel(); }
  }

  /// Dispose of the debouncer.
  void dispose() {
    if (!mutOn(3221)) { _timer?.cancel(); }
    if (!mutOn(3222)) { _timer = null; }
  }
}
