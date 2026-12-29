import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/load_failed.dart';
import '../../../../core/friendly_error.dart';
import '../../../communication/presentation/open_conversation.dart';
import '../../../scheduling/domain/session_glance.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';
import '../../data/models/coach_page_model.dart';
import '../providers/gamification_providers.dart';

/// Who the member's coach is: photo, a word about them, what they are good at.
class TrainerPublicProfileScreen extends ConsumerWidget {
  final String trainerId;

  const TrainerPublicProfileScreen({super.key, required this.trainerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'ملف المدرب' : 'Trainer Profile'),
        actions: [
          FeatureFlagGate(
            flag: FeatureFlagKeys.communicationChat,
            child: IconButton(
              icon: const Icon(Icons.chat_bubble_outline),
              tooltip: isArabic ? 'محادثة' : 'Chat',
              onPressed: () => openChatWith(context, ref, trainerId),
            ),
          ),
        ],
      ),
      body: TabletBody(
        child: ref.watch(coachPageProvider(trainerId)).when(
              data: (coach) => _CoachContent(coach: coach, isArabic: isArabic),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => LoadFailed(
                message: friendlyError(e, isArabic: isArabic),
                onRetry: () => ref.invalidate(coachPageProvider(trainerId)),
              ),
            ),
      ),
    );
  }
}

class _CoachContent extends ConsumerWidget {
  final CoachPage coach;
  final bool isArabic;

  const _CoachContent({required this.coach, required this.isArabic});

  String get _name => isArabic ? 'كابتن ${coach.name}' : 'Coach ${coach.name}';

  /// How many sessions the member had with this coach; null before the first.
  String? _together(WidgetRef ref) {
    final sessions = ref.watch(mySessionsAllProvider).valueOrNull ?? const <SessionModel>[];
    final n = SessionsBook.attended(sessions.where((s) => s.trainerId == coach.trainerId).toList());
    if (n == 0) return null;
    return isArabic
        ? 'حصصكم سوا لحد دلوقتي: ${sessionsAr(n)}'
        : 'Together so far: ${n == 1 ? '1 session' : '$n sessions'}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final together = _together(ref);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        Center(child: AvatarWidget(name: coach.name, imageUrl: coach.photoUrl, size: 120)),
        const SizedBox(height: 16),
        Text(_name, textAlign: TextAlign.center, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        if (together != null) ...[
          const SizedBox(height: 4),
          Text(together, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: context.mutedText)),
        ],
        if (coach.specialities.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [for (final speciality in coach.specialities) _Speciality(speciality)],
          ),
        ],
        if (coach.bio case final bio?) ...[
          const SizedBox(height: 20),
          AppCard(padding: const EdgeInsets.all(16), child: Text(bio, style: text.bodyLarge?.copyWith(height: 1.6))),
        ],
        if (ref.watch(coachRatingsOnProvider)) _Ratings(trainerId: coach.trainerId, isArabic: isArabic),
      ],
    );
  }
}

class _Speciality extends StatelessWidget {
  final String name;

  const _Speciality(this.name);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: context.softFill, borderRadius: BorderRadius.circular(20)),
        child: Text(name,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: context.chipText, fontWeight: FontWeight.w600)),
      );
}

/// What clients say, in a gym that lets them rate. Nothing until somebody did, and nothing when it
/// cannot be loaded: the page is about the coach.
class _Ratings extends ConsumerWidget {
  final String trainerId;
  final bool isArabic;

  const _Ratings({required this.trainerId, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final said = ref.watch(trainerPublicProfileProvider(trainerId)).valueOrNull;
    if (said == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        _stats(said),
        if (said.comments.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(isArabic ? 'آراء العملاء' : 'Client Reviews',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          for (final comment in said.comments)
            AppCard(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: Padding(padding: const EdgeInsets.all(12), child: Text(comment)),
            ),
        ],
      ],
    );
  }

  Widget _stats(CoachPageModel said) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (said.rating case final rating?)
            _StatItem(value: rating.toStringAsFixed(1), label: isArabic ? 'التقييم' : 'Rating', icon: Icons.star),
          if (said.monthsAsBest > 0)
            _StatItem(
              value: '${said.monthsAsBest}',
              label: isArabic ? 'مرات مدرب الشهر' : 'Coach of the month',
              icon: Icons.emoji_events,
            ),
        ],
      );
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _StatItem({required this.value, required this.label, required this.icon});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Icon(icon, color: Colors.amber, size: 20),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}
