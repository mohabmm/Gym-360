import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'mut_switch.dart';

SendPort? _p;
void mutSet(int m) { mutActive = m; _p?.send(m); }

/// Ends this test process when a mutant makes the code spin forever.
Future<void> mutWatch() async {
  final r = ReceivePort();
  await Isolate.spawn(_watch, r.sendPort);
  _p = await r.first as SendPort;
  Zone.root.createPeriodicTimer(const Duration(seconds: 2), (_) => _p!.send(mutActive));
}

void _watch(SendPort s) {
  final r = ReceivePort(); s.send(r.sendPort); var last = DateTime.now(); var since = DateTime.now(); var m = 0;
  r.listen((x) { last = DateTime.now(); if (x != m) since = DateTime.now(); m = x as int; });
  Timer.periodic(const Duration(seconds: 2), (_) {
    if (DateTime.now().difference(last).inSeconds > 40 || m != 0 && DateTime.now().difference(since).inSeconds > 75) { File('${Platform.environment['MUT_STATE'] ?? '/home/claude/mut/state'}/hang.$m').writeAsStringSync('$m'); exit(79); }
  });
}
