import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Closes a screen once its work is saved, handing [result] back to whoever opened it.
///
/// Opened by its own address (a web reload, a typed link) there is no screen underneath:
/// popping then threw and the saved form stayed on screen. In that case go to [fallback],
/// the page the screen belongs under.
void closeScreen(BuildContext context, {required String fallback, Object? result}) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop(result);
    return;
  }
  GoRouter.maybeOf(context)?.go(fallback);
}
