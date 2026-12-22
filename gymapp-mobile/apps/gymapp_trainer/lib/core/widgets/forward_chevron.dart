import 'package:flutter/material.dart';

/// The "opens the next page" arrow at the end of a row.
///
/// `Icons.chevron_right` already flips by itself on Arabic screens (it points left there), so it
/// must not be swapped for `chevron_left` by hand: doing both turned it back to the right.
class ForwardChevron extends StatelessWidget {
  final Color? color;
  const ForwardChevron({super.key, this.color});

  @override
  Widget build(BuildContext context) => Icon(Icons.chevron_right, color: color);
}
