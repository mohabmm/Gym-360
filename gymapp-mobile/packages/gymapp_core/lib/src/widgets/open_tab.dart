import 'package:flutter/widgets.dart';

/// For a bar at the bottom, which stays free to press while a sheet covers the page in [pages]:
/// closes the sheet, then runs [open], so that what was pressed is what is seen.
///
/// A sheet or a page that holds something back (a save on its way, numbers typed and not saved)
/// hears that somebody wants to leave, as Back tells it. While it stays, [open] is not run.
Future<void> openTab(GlobalKey<NavigatorState> pages, VoidCallback open) async {
  if (!await _isFree(pages)) return;
  open();
  // A page that lay over another tab's sheet (a tapped notice) is gone now, and the sheet is on top.
  await WidgetsBinding.instance.endOfFrame;
  await _isFree(pages);
}

/// Closes what is open over the router's page, until only the page is left (true) or something
/// has to stay (false).
Future<bool> _isFree(GlobalKey<NavigatorState> pages) async {
  for (var top = _topOf(pages); top != null; top = _topOf(pages)) {
    if (_holdsBack(top)) {
      await top.navigator!.maybePop();
      // A chat answers by going back to the list, which holds nothing back.
      await WidgetsBinding.instance.endOfFrame;
      if (top == _topOf(pages) && _holdsBack(top)) return false;
    } else if (top.settings is Page) {
      return true;
    } else {
      top.navigator!.pop();
    }
  }
  return true;
}

bool _holdsBack(Route<dynamic> route) => route.popDisposition == RoutePopDisposition.doNotPop;

Route<dynamic>? _topOf(GlobalKey<NavigatorState> pages) {
  Route<dynamic>? top;
  pages.currentState?.popUntil((route) {
    top = route;
    return true;
  });
  return top;
}
