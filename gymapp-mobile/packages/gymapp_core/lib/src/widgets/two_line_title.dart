import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

/// An app bar's title with the name of what is open under it.
class TwoLineTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const TwoLineTitle(this.title, this.subtitle, {super.key});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: (mutOn(3929) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        if ((mutOn(3930) ? (!(subtitle.isNotEmpty)) : mutOn(3931) ? (subtitle.isEmpty) : (subtitle.isNotEmpty)))
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
      ]);
}
