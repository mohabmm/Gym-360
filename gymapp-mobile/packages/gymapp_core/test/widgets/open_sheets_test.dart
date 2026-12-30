import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

final _pages = GlobalKey<NavigatorState>();

/// Two of the router's pages, the second on top.
Future<void> _openPages(WidgetTester tester) => tester.pumpWidget(MaterialApp(
      home: Navigator(
        key: _pages,
        pages: const [
          MaterialPage(child: Scaffold(body: Text('list'))),
          MaterialPage(child: Scaffold(body: Text('details'))),
        ],
        onDidRemovePage: (_) {},
      ),
    ));

Future<void> _openSheet(WidgetTester tester, Widget sheet) async {
  showModalBottomSheet<void>(context: tester.element(find.text('details')), builder: (_) => sheet).ignore();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('every sheet over the page closes; the pages stay', (tester) async {
    await _openPages(tester);
    await _openSheet(tester, const Text('first'));
    await _openSheet(tester, const Text('second'));

    expect(closeOpenSheets(_pages.currentState), isTrue);
    await tester.pumpAndSettle();

    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsNothing);
    expect(find.text('details'), findsOneWidget);
  });

  testWidgets('one that may not close yet stays, and hears once that somebody wants to leave', (tester) async {
    await _openPages(tester);
    var asked = 0;
    await _openSheet(
      tester,
      PopScope(canPop: false, onPopInvokedWithResult: (_, __) => asked++, child: const Text('typed words')),
    );

    expect(closeOpenSheets(_pages.currentState), isFalse);
    await tester.pumpAndSettle();

    expect(find.text('typed words'), findsOneWidget);
    expect(asked, 1);
  });

  testWidgets('with nothing open, or no page yet, the way is free', (tester) async {
    await _openPages(tester);

    expect(closeOpenSheets(_pages.currentState), isTrue);
    expect(closeOpenSheets(null), isTrue);
    await tester.pumpAndSettle();

    expect(find.text('details'), findsOneWidget);
  });
}
