import 'package:flutter/material.dart';

/// An app bar's title with the name of what is open under it.
class TwoLineTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const TwoLineTitle(this.title, this.subtitle, {super.key});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (subtitle.isNotEmpty)
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
      ]);
}
