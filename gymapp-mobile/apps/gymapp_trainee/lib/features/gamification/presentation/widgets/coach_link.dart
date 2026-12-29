import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router.dart';

/// The coach's name, wherever it stands: a tap opens their page. Without an id it is plain text.
class CoachLink extends StatelessWidget {
  final String? trainerId;
  final Text name;

  const CoachLink({super.key, required this.trainerId, required this.name});

  @override
  Widget build(BuildContext context) {
    final id = trainerId;
    if (id == null || id.isEmpty) return name;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.push(AppRoutes.trainerProfile.replaceFirst(':trainerId', id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: name),
            Icon(Icons.chevron_right, size: 18, color: name.style?.color),
          ],
        ),
      ),
    );
  }
}
