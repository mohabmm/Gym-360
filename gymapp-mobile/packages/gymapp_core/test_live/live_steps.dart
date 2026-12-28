import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

typedef _Step = Future<Object?> Function(String argument);

/// What a person can do to the running app, one line of text per step.
class LiveSteps {
  LiveSteps(this.tester, this.shots);

  final WidgetTester tester;
  final Directory shots;
  final _errors = <String>[];

  late final Map<String, _Step> _steps = {
    'tap': (text) => _tap(_byText(text)),
    'tip': (text) => _tap(find.byTooltip(text)),
    'at': (point) => _tapAt(_numbers(point)),
    'hold': (text) => tester.longPress(_byText(text)),
    'type': _type,
    'drag': (n) => _drag(_numbers(n)),
    'back': (_) => tester.binding.handlePopRoute(),
    'go': (path) async => GoRouter.of(tester.element(find.byType(Navigator).last)).go(path),
    'where': (_) async =>
        GoRouter.of(tester.element(find.byType(Navigator).last)).routerDelegate.currentConfiguration.uri,
    'phone': (n) async => phone(Size(_numbers(n)[0], _numbers(n)[1]), _numbers(n)[2]),
    'keyboard': (height) async => _keyboard(double.parse(height)),
    'wait': (ms) => tester.pump(Duration(milliseconds: int.parse(ms))),
    'texts': (_) async => _texts(),
    'fields': (_) async => _fields(),
    'shot': _shot,
    'quit': (_) async => 'bye',
  };

  /// Runs one step, gives the app time to answer, and tells what broke since the step before.
  Future<String> run(String line) async {
    final space = line.indexOf(' ');
    final name = space < 0 ? line : line.substring(0, space);
    final step = _steps[name];
    if (step == null) return 'steps: ${_steps.keys.join(', ')}';
    String answer;
    try {
      answer = '${await step(space < 0 ? '' : line.substring(space + 1)) ?? 'ok'}';
    } catch (e) {
      answer = 'COULD NOT: ${'$e'.split('\n').first}';
    }
    if (name != 'quit') await tester.pump(const Duration(milliseconds: 700));
    final broken = _errors.join('\n');
    _errors.clear();
    return broken.isEmpty ? answer : '$answer\n!! $broken';
  }

  void note(FlutterErrorDetails details) {
    final widget = RegExp(r'\w+:file:\S+').firstMatch(details.toString())?.group(0) ?? '';
    _errors.add('${details.exceptionAsString().split('\n').take(3).join(' ')} $widget ${_ours(details.stack)}');
  }

  bool noteUncaught(Object error, StackTrace stack) {
    _errors.add('UNCAUGHT $error ${_ours(stack)}');
    return true;
  }

  /// The lines of a stack that are this app's own code.
  static String _ours(StackTrace? stack) =>
      '$stack'.split('\n').where((line) => line.contains('package:gymapp')).take(4).join(' ');

  /// The phone in the hand: its size, notch and home bar, and how large its owner set the text.
  void phone(Size size, double textScale) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    final notch = FakeViewPadding(top: size.height > 800 ? 47 : 24, bottom: size.height > 800 ? 34 : 0);
    tester.view.padding = notch;
    tester.view.viewPadding = notch;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.binding.setSurfaceSize(size);
  }

  void _keyboard(double height) => tester.view.viewInsets = FakeViewPadding(bottom: height);

  /// "text", or "2:text" for the third one that says it. Whole text first, then a part of it.
  Finder _byText(String text) {
    final numbered = RegExp(r'^(\d+):(.*)$').firstMatch(text);
    final wanted = numbered?.group(2) ?? text;
    final whole = _onScreen(find.text(wanted, findRichText: true));
    final found = whole.isNotEmpty ? whole : _onScreen(find.textContaining(wanted, findRichText: true));
    if (found.isEmpty) throw StateError('nobody can see "$wanted" here');
    final element = found[int.parse(numbered?.group(1) ?? '0')];
    return find.byElementPredicate((e) => e == element);
  }

  /// What can be pressed first; else what only shows (a hint inside a picker, say).
  List<Element> _onScreen(Finder finder) {
    final pressable = finder.hitTestable().evaluate().toList();
    final screen = Offset.zero & tester.view.physicalSize;
    return pressable.isNotEmpty
        ? pressable
        : finder.evaluate().where((e) => screen.contains(tester.getCenter(find.byElementPredicate((x) => x == e)))).toList();
  }

  Future<void> _tap(Finder finder) => tester.tap(finder, warnIfMissed: false);

  Future<void> _tapAt(List<double> p) => tester.tapAt(Offset(p[0], p[1]));

  /// From x,y, by dx,dy.
  Future<void> _drag(List<double> n) => tester.dragFrom(Offset(n[0], n[1]), Offset(n[2], n[3]));

  Future<void> _type(String argument) {
    final space = argument.indexOf(' ');
    final field = find.byType(EditableText).at(int.parse(argument.substring(0, space)));
    return tester.enterText(field, argument.substring(space + 1));
  }

  String _fields() => [
        for (final (i, e) in find.byType(EditableText).evaluate().indexed)
          '$i ${tester.getRect(find.byElementPredicate((x) => x == e))} "${(e.widget as EditableText).controller.text}"',
      ].join('\n');

  String _texts() {
    final lines = <String>[];
    for (final e in find.byType(RichText).hitTestable().evaluate()) {
      final text = (e.widget as RichText).text.toPlainText();
      final at = (e.renderObject! as RenderBox).localToGlobal(Offset.zero);
      if (text.trim().isNotEmpty) lines.add('${at.dx.round()},${at.dy.round()} $text');
    }
    return lines.join('\n');
  }

  Future<String> _shot(String name) async {
    // ignore: invalid_use_of_protected_member
    final layer = tester.binding.renderViews.first.layer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize, pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('${shots.path}/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(png!.buffer.asUint8List());
    return file.path;
  }

  static List<double> _numbers(String text) => text.split(RegExp('[ ,]+')).map(double.parse).toList();
}
