import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';

/// Calls [onResume] each time the app comes back to the front, so a screen left open while the
/// coach was away (a session confirmed, a package renewed at the desk) is not showing old data.
class RefreshOnResume extends StatefulWidget {
  final VoidCallback onResume;
  final Widget child;

  const RefreshOnResume({super.key, required this.onResume, required this.child});

  @override
  State<RefreshOnResume> createState() => _RefreshOnResumeState();
}

class _RefreshOnResumeState extends State<RefreshOnResume> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    if (!mutOn(8024)) { WidgetsBinding.instance.addObserver(this); }
  }

  @override
  void dispose() {
    if (!mutOn(8025)) { WidgetsBinding.instance.removeObserver(this); }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((mutOn(8026) ? (state != AppLifecycleState.resumed) : (state == AppLifecycleState.resumed))) if (!mutOn(8027)) { widget.onResume(); }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
