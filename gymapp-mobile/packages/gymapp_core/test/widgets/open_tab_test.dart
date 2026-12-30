import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

final _pages = GlobalKey<NavigatorState>();

/// Two of the router's pages, [top] over the list.
Future<void> _openPages(WidgetTester tester, {Widget top = const Text('details')}) => tester.pumpWidget(MaterialApp(
      home: Navigator(
        key: _pages,
        pages: [
          const MaterialPage(child: Scaffold(body: Text('list'))),
          MaterialPage(child: Scaffold(body: top)),
        ],
        onDidRemovePage: (_) {},
      ),
    ));

Future<void> _openSheet(WidgetTester tester, Widget sheet) async {
  showModalBottomSheet<void>(context: tester.element(find.text('details')), builder: (_) => sheet).ignore();
  await tester.pumpAndSettle();
}

/// Presses a tab; true when it opened.
Future<bool> _press(WidgetTester tester, [GlobalKey<NavigatorState>? pages]) async {
  var opened = false;
  openTab(pages ?? _pages, () => opened = true).ignore();
  await tester.pumpAndSettle();
  return opened;
}

/// Holds Back until it is asked, like a chat that goes back to its list first.
class _GivesWay extends StatefulWidget {
  const _GivesWay();

  @override
  State<_GivesWay> createState() => _GivesWayState();
}

class _GivesWayState extends State<_GivesWay> {
  bool _holds = true;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_holds,
        onPopInvokedWithResult: (didPop, _) => didPop ? null : setState(() => _holds = false),
        child: Text(_holds ? 'chat' : 'chats'),
      );
}

void main() {
  testWidgets('every sheet over the page closes, then the tab opens; the pages stay', (tester) async {
    await _openPages(tester);
    await _openSheet(tester, const Text('first'));
    await _openSheet(tester, const Text('second'));

    expect(await _press(tester), isTrue);

    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsNothing);
    expect(find.text('details'), findsOneWidget);
  });

  testWidgets('a sheet or a page that may not close yet stays, hears it once, and the tab does not open', (tester) async {
    var asked = 0;
    Widget typed(String text) =>
        PopScope(canPop: false, onPopInvokedWithResult: (_, __) => asked++, child: Text(text));

    await _openPages(tester);
    await _openSheet(tester, typed('typed in a sheet'));
    expect((await _press(tester), asked), (false, 1));
    expect(find.text('typed in a sheet'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _openPages(tester, top: typed('typed in a page'));
    expect((await _press(tester), asked), (false, 2));
    expect(find.text('typed in a page'), findsOneWidget);
  });

  testWidgets('one that gives way when asked does not need a second press', (tester) async {
    await _openPages(tester, top: const _GivesWay());

    expect(await _press(tester), isTrue);
    expect(find.text('chats'), findsOneWidget);
  });

  testWidgets('with nothing open, or no page yet, the tab opens', (tester) async {
    await _openPages(tester);

    expect(await _press(tester), isTrue);
    expect(find.text('details'), findsOneWidget);
    expect(await _press(tester, GlobalKey<NavigatorState>()), isTrue);
  });
}
