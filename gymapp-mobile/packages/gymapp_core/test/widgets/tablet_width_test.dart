import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A page with a counter in its body and a button bar pinned to the bottom, as the
/// phone-first pages of the three apps are built.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => InkWell(
        key: const Key('body'),
        onTap: () => setState(() => taps++),
        child: SizedBox(width: double.infinity, height: 200, child: Text('taps $taps')),
      );
}

const _page = MaterialApp(
  home: Scaffold(
    body: TabletBody(child: _Counter()),
    bottomNavigationBar: TabletBar(child: SizedBox(key: Key('bar'), height: 56)),
  ),
);

Future<void> _show(WidgetTester tester, Size screen) async {
  tester.view.physicalSize = screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_page);
}

double _width(WidgetTester tester, String key) => tester.getSize(find.byKey(Key(key))).width;

double _left(WidgetTester tester, String key) => tester.getTopLeft(find.byKey(Key(key))).dx;

void main() {
  testWidgets('on a phone the body and the bar fill the screen as before', (tester) async {
    await _show(tester, const Size(390, 844));

    expect([_width(tester, 'body'), _width(tester, 'bar')], [390, 390]);
    expect([_left(tester, 'body'), _left(tester, 'bar')], [0, 0]);
  });

  testWidgets('on an iPad the body and the bar are centred and capped', (tester) async {
    await _show(tester, const Size(820, 1180));
    expect([_width(tester, 'body'), _width(tester, 'bar')], [720, 720]);
    expect([_left(tester, 'body'), _left(tester, 'bar')], [50, 50]);

    await _show(tester, const Size(1366, 1024));
    expect([_width(tester, 'body'), _width(tester, 'bar')], [960, 960]);
    expect([_left(tester, 'body'), _left(tester, 'bar')], [203, 203]);
  });

  testWidgets('turning an iPad mini across the tablet breakpoint keeps the page state', (tester) async {
    await _show(tester, const Size(744, 1133));
    await tester.tap(find.byKey(const Key('body')));
    await tester.pump();
    expect(find.text('taps 1'), findsOneWidget);

    await _show(tester, const Size(1133, 744));

    expect(find.text('taps 1'), findsOneWidget);
    expect(_width(tester, 'body'), 960);
  });

  testWidgets('RtlScaffold keeps its body state across the breakpoint too', (tester) async {
    Future<void> show(Size screen) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: RtlScaffold(isArabic: true, body: _Counter())));
    }

    await show(const Size(744, 1133));
    await tester.tap(find.byKey(const Key('body')));
    await tester.pump();
    await show(const Size(1133, 744));

    expect(find.text('taps 1'), findsOneWidget);
  });
}
