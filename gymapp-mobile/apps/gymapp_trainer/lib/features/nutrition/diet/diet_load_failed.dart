import 'package:flutter/material.dart';

import 'trainer_diet_strings.dart';

/// "Couldn't load · Try again" in the place of what did not load.
class DietLoadFailed extends StatelessWidget {
  final TrainerDietStrings s;
  final VoidCallback onRetry;

  const DietLoadFailed({super.key, required this.s, required this.onRetry});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(s.loadFailed)),
        TextButton(onPressed: onRetry, child: Text(s.retry)),
      ]);
}
