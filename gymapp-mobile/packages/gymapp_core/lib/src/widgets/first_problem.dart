import 'package:flutter/material.dart';

/// A save refused because of a box: the box may be above or below what is on screen (a small phone,
/// big letters, the keyboard), and then the button looks dead. These bring it into view.
extension FirstProblem on FormState {
  /// As `validate()`; the first box that is not right is scrolled to, with its line under it.
  bool validateInView() {
    final wrong = validateGranularly().toList();
    if (wrong.isEmpty) return true;
    wrong.sort((a, b) => _top(a.context).compareTo(_top(b.context)));
    _showOnceDrawn(() => wrong.first.mounted ? wrong.first.context : null);
    return false;
  }
}

/// Scrolls to [problem], a line that a window writes by itself. Call it with the `setState` that adds it.
void showProblem(GlobalKey problem) => _showOnceDrawn(() => problem.currentContext);

double _top(BuildContext box) => (box.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy;

/// The red line has its place only after the next frame.
void _showOnceDrawn(BuildContext? Function() where) => WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = where();
      if (context == null) return;
      Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
