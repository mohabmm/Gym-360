import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../../../communication/presentation/open_conversation.dart';
import '../../../progress/presentation/providers/progress_providers.dart';
import '../../data/models/coach_page_model.dart';
import '../providers/gamification_providers.dart';

class TrainerPublicProfileScreen extends ConsumerWidget {
  final String trainerId;

  const TrainerPublicProfileScreen({super.key, required this.trainerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4596) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final profileAsync =
        ref.watch(trainerPublicProfileProvider(trainerId));
    final coach = ref.watch(assignedCoachProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4597) ? (!(isArabic)) : (isArabic)) ? 'ملف المدرب' : 'Trainer Profile'),
        actions: [
          FeatureFlagGate(
            flag: FeatureFlagKeys.communicationChat,
            child: IconButton(
              icon: const Icon(Icons.chat_bubble_outline),
              tooltip: (mutOn(4598) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Chat',
              onPressed: () => openChatWith(context, ref, trainerId),
            ),
          ),
        ],
      ),
      body: TabletBody(child: profileAsync.when(
        data: (page) => _ProfileContent(
            page: page, name: (mutOn(4599) ? (coach.id != trainerId) : (coach.id == trainerId)) ? coach.name : null, isArabic: isArabic),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(message: friendlyError(e, isArabic: isArabic)),
      )),
    );
  }
}

class _ProfileContent extends StatelessWidget {
  final CoachPageModel page;
  final String? name;
  final bool isArabic;

  const _ProfileContent({required this.page, required this.name, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final coach = name ?? ((mutOn(4600) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Coach');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(child: AvatarWidget(name: coach, size: 96)),
        const SizedBox(height: 12),
        Text(coach, textAlign: TextAlign.center, style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        _stats(),
        if ((mutOn(4601) ? (!(page.comments.isNotEmpty)) : mutOn(4602) ? (page.comments.isEmpty) : (page.comments.isNotEmpty))) ...[
          const SizedBox(height: 16),
          Text((mutOn(4603) ? (!(isArabic)) : (isArabic)) ? 'آراء العملاء' : 'Client Reviews',
              style: theme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          for (final comment in page.comments)
            AppCard(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: Padding(padding: const EdgeInsets.all(12), child: Text(comment)),
            ),
        ],
      ],
    );
  }

  Widget _stats() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StatItem(
            value: page.rating?.toStringAsFixed(1) ?? '—',
            label: (mutOn(4604) ? (!(isArabic)) : (isArabic)) ? 'التقييم' : 'Rating',
            icon: Icons.star,
            color: Colors.amber,
          ),
          if ((mutOn(4605) ? (page.monthsAsBest >= 0) : mutOn(4606) ? (page.monthsAsBest <= 0) : (page.monthsAsBest > 0)))
            _StatItem(
              value: '${page.monthsAsBest}',
              label: (mutOn(4607) ? (!(isArabic)) : (isArabic)) ? 'مرات مدرب الشهر' : 'Coach of the month',
              icon: Icons.emoji_events,
              color: Colors.amber,
            ),
        ],
      );
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 16)),
        Text(label,
            style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
