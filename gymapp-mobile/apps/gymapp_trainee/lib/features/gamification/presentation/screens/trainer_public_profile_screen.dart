import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../communication/presentation/providers/communication_providers.dart';
import '../../../progress/presentation/providers/progress_providers.dart';
import '../../data/models/coach_page_model.dart';
import '../providers/gamification_providers.dart';

class TrainerPublicProfileScreen extends ConsumerWidget {
  final String trainerId;

  const TrainerPublicProfileScreen({super.key, required this.trainerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final profileAsync =
        ref.watch(trainerPublicProfileProvider(trainerId));
    final coach = ref.watch(assignedCoachProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'ملف المدرب' : 'Trainer Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: isArabic ? 'محادثة' : 'Chat',
            onPressed: () => _startChat(context, ref),
          ),
        ],
      ),
      body: TabletBody(child: profileAsync.when(
        data: (page) => _ProfileContent(
            page: page, name: coach.id == trainerId ? coach.name : null, isArabic: isArabic),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(message: friendlyError(e, isArabic: isArabic)),
      )),
    );
  }

  Future<void> _startChat(BuildContext context, WidgetRef ref) async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final auth = ref.read(authProvider).valueOrNull;
    final gymId = auth?.currentGymId;
    if (gymId == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic ? 'لا يوجد جيم نشط' : 'No active gym'),
      ));
      return;
    }
    try {
      final apiClient = ref.read(apiClientProvider);
      final conversationId = await apiClient.post<String>(
        ApiEndpoints.conversations,
        data: {'gymId': gymId, 'participant2': trainerId},
        parser: (data) => data.toString(),
      );
      ref.read(activeConversationIdProvider.notifier).state =
          conversationId;
      ref.invalidate(conversationsProvider);
      if (!context.mounted) return;
      context.go(AppRoutes.chat);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic
            ? 'تعذر بدء المحادثة. حاول مرة أخرى.'
            : 'Could not start chat. Try again.'),
      ));
    }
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
    final coach = name ?? (isArabic ? 'المدرب' : 'Coach');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(child: AvatarWidget(name: coach, size: 96)),
        const SizedBox(height: 12),
        Text(coach, textAlign: TextAlign.center, style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        _stats(),
        if (page.comments.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(isArabic ? 'آراء العملاء' : 'Client Reviews',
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
            label: isArabic ? 'التقييم' : 'Rating',
            icon: Icons.star,
            color: Colors.amber,
          ),
          if (page.monthsAsBest > 0)
            _StatItem(
              value: '${page.monthsAsBest}',
              label: isArabic ? 'مرات مدرب الشهر' : 'Coach of the month',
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
