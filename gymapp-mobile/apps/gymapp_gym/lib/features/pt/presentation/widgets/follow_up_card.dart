import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/contact_buttons.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/router.dart';

/// «من 3 أيام» / "3 days ago"; «اليوم» on the day itself.
String daysAgoText(int days, {required bool isArabic}) {
  if (days <= 0) return isArabic ? 'اليوم' : 'today';
  return isArabic ? 'من ${daysAr(days)}' : '$days ${days == 1 ? 'day' : 'days'} ago';
}

/// Somebody the desk should talk to: who, why, and the buttons to call or write. The card opens their page.
class FollowUpCard extends StatelessWidget {
  final ({String id, String name, String? phone}) person;
  final String details;

  /// A mark under the details, like "over 14 days".
  final Widget? mark;

  /// The coach the next package is most likely with.
  final String? trainerId;

  const FollowUpCard({super.key, required this.person, required this.details, this.mark, this.trainerId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final name = person.name.isEmpty ? (isArabic ? 'عضو' : 'Member') : person.name;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 8, 6),
      onTap: () => context.push('/members/${person.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(child: Text(name.characters.first)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(details, style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText)),
              if (mark case final sign?) ...[const SizedBox(height: 8), sign],
            ]),
          ),
          const Icon(Icons.chevron_right, color: AppColors.grey400),
        ]),
        const SizedBox(height: 4),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          TextButton.icon(
            key: ValueKey('sell-to-${person.id}'),
            icon: const Icon(Icons.card_membership_outlined, size: 18),
            label: Text(isArabic ? 'بيع' : 'Sell'),
            onPressed: () => context.push(RoutePaths.saleTo(person.id, trainerId: trainerId)),
          ),
          ContactButtons(person.phone),
        ]),
      ]),
    );
  }
}
