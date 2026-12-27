import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../theme/responsive.dart';

/// The widest a phone-first page grows on this screen: no limit on phones,
/// [ResponsiveContext.maxContentWidth] on tablets, or [maxWidth] when given.
double _tabletCap(BuildContext context, double? maxWidth) =>
    (mutOn(3716) ? (!(context.isTablet)) : (context.isTablet)) ? ((mutOn(3717) ? ((context.maxContentWidth)) : (maxWidth ?? context.maxContentWidth))) : double.infinity;

/// Keeps a page body readable on a tablet: centred and no wider than the tablet cap,
/// so cards, fields and buttons don't stretch across an iPad in landscape.
///
/// On a phone the body is laid out exactly as it was without this widget. The widget
/// tree keeps one shape at every width, so turning the tablet (or resizing a split
/// view) across the tablet breakpoint never rebuilds the body and loses its state.
class TabletBody extends StatelessWidget {
  final Widget child;
  final double? maxWidth;

  const TabletBody({super.key, required this.child, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    final cap = _tabletCap(context, maxWidth);
    return Align(
      alignment: (mutOn(3718) ? (!(cap.isFinite)) : (cap.isFinite)) ? Alignment.topCenter : Alignment.topLeft,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: cap), child: child),
    );
  }
}

/// The same limit for a bar pinned to the bottom of a page (a save or pay button):
/// as wide as the screen on a phone, as wide as the page body on a tablet.
class TabletBar extends StatelessWidget {
  final Widget child;
  final double? maxWidth;

  const TabletBar({super.key, required this.child, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    return Align(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _tabletCap(context, maxWidth)),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
