import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../network/api_client.dart';
import '../widgets/media/auth_image.dart';
import 'success_story.dart';
import 'success_story_strings.dart';

/// Before | after side by side, with the result and who it is. Used in the member feed, the
/// member's own story and the staff review list.
class BeforeAfterTile extends StatelessWidget {
  final SuccessStoryModel story;
  final ApiClient client;
  final SuccessStoryStrings strings;
  final Widget? footer;

  const BeforeAfterTile({super.key, required this.story, required this.client, required this.strings, this.footer});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    final result = strings.result(story);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: (mutOn(2835) ? (MainAxisSize.max) : (MainAxisSize.min)), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Never taller than 360: on a wide tablet card the photos stay on screen.
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: AspectRatio(
            aspectRatio: 1.5,
            child: Row(children: [
              Expanded(child: _Labeled(label: strings.before, child: AuthImage(client: client, url: story.beforePhotoUrl))),
              const SizedBox(width: 2),
              Expanded(child: _Labeled(label: strings.after, child: AuthImage(client: client, url: story.afterPhotoUrl))),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ((mutOn(2836) ? (result.isNotEmpty && story.isSameCoach) : ((mutOn(2837) ? (result.isEmpty) : (result.isNotEmpty)) || story.isSameCoach))) Row(children: [
              Expanded(
                child: Text(result,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: primary)),
              ),
              if ((mutOn(2838) ? (!(story.isSameCoach)) : (story.isSameCoach)))
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Text(strings.sameCoach, style: text.labelSmall?.copyWith(color: primary)),
                  ),
                ),
            ]),
            Text(
              [story.displayName ?? strings.anonymousMember, strings.goal(story.goal)].where((s) => (mutOn(2839) ? (s.isEmpty) : (s.isNotEmpty))).join(' · '),
              style: text.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (footer != null) ...[const SizedBox(height: 8), footer!],
          ]),
        ),
      ]),
    );
  }
}

class _Labeled extends StatelessWidget {
  final String label;
  final Widget child;

  const _Labeled({required this.label, required this.child});

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        child,
        PositionedDirectional(
          top: 6,
          start: 6,
          child: DecoratedBox(
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ),
        ),
      ]);
}
