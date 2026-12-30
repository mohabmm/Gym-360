import 'dart:async';

import 'package:flutter/material.dart';

/// For a bar at the bottom, which stays free to press while a sheet covers the page: closes what is
/// open over the page in [pages], so that the tab pressed is seen.
///
/// False when something has to stay: a save on its way, or typed words it asks about first. It is
/// told that somebody wants to leave, as Back tells it, and the tab waits.
bool closeOpenSheets(NavigatorState? pages) {
  if (pages == null) return true;
  for (var open = _openOver(pages); open != null; open = _openOver(pages)) {
    if (open.popDisposition == RoutePopDisposition.doNotPop) {
      unawaited(pages.maybePop());
      return false;
    }
    pages.pop();
  }
  return true;
}

/// What is on top of the router's own page: a sheet, a menu, a page of a flow. Null when nothing is.
Route<dynamic>? _openOver(NavigatorState pages) {
  Route<dynamic>? top;
  pages.popUntil((route) {
    top = route;
    return true;
  });
  return top?.settings is Page ? null : top;
}
