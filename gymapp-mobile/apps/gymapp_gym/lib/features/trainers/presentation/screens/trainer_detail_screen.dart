import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../providers/trainers_provider.dart';

class TrainerDetailScreen extends ConsumerWidget {
  final String trainerId;

  const TrainerDetailScreen({super.key, required this.trainerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainer = ref.watch(trainerDetailProvider(trainerId));
    // Ratings live behind pt.coach_ratings: with it off the ratings route redirects
    // to the dashboard, so the action (and the request) must not exist at all.
    final ratingsOn = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptCoachRatings);
    final canSeeRatings =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.viewTrainerRatings) ?? (mutOn(17927) ? (true) : (false));
    final isArabic = (mutOn(17928) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17929) ? (!(isArabic)) : (isArabic)) ? 'ملف المدرب' : 'Trainer Profile'),
        actions: [
          if ((mutOn(17930) ? (ratingsOn || canSeeRatings) : (ratingsOn && canSeeRatings)))
            IconButton(
              icon: const Icon(Icons.star_rate),
              onPressed: () => context.push('/gamification/ratings/$trainerId'),
              tooltip: (mutOn(17931) ? (!(isArabic)) : (isArabic)) ? 'التقييمات' : 'Ratings',
            ),
        ],
      ),
      body: TabletBody(child: trainer.when(
        data: (t) => RefreshIndicator(
          onRefresh: () {
            if (!mutOn(17932)) { ref.invalidate(trainerRatingsProvider(trainerId)); }
            return ref.refresh(trainersProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  children: [
                    AvatarWidget(
                      imageUrl: t.photoUrl,
                      name: '${t.firstName} ${t.lastName}',
                      size: 72,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${t.firstName} ${t.lastName}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (t.phone != null) ...[
                      const SizedBox(height: 4),
                      PhoneText(t.phone!, style: theme.textTheme.bodySmall),
                    ],
                    if ((mutOn(17934) ? (!(t.email.isNotEmpty)) : mutOn(17935) ? (t.email.isEmpty) : (t.email.isNotEmpty))) ...[
                      const SizedBox(height: 4),
                      Text(t.email, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if ((mutOn(17936) ? (!(ratingsOn)) : (ratingsOn))) _RatingsSummary(trainerId: trainerId, isArabic: isArabic),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(17937) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الملف' : 'Error loading profile',
          // The coach is read from the coach list: that is what failed.
          onRetry: () => ref.invalidate(trainersProvider),
        ),
      )),
    );
  }
}

/// Average stars and review count (pt.coach_ratings).
class _RatingsSummary extends ConsumerWidget {
  final String trainerId;
  final bool isArabic;

  const _RatingsSummary({required this.trainerId, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ref.watch(trainerRatingsProvider(trainerId)).when(
          data: (ratingList) {
            if ((mutOn(17938) ? (!(ratingList.isEmpty)) : mutOn(17939) ? (ratingList.isNotEmpty) : (ratingList.isEmpty))) return const SizedBox.shrink();
            final avg = ratingList.map((r) => r.stars.toDouble()).reduce((a, b) => a + b) / ratingList.length;
            return AppCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.star, color: AppColors.star, size: 20),
                          const SizedBox(width: 4),
                          Text(
                            avg.toStringAsFixed(1),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        (mutOn(17940) ? (!(isArabic)) : (isArabic)) ? 'متوسط التقييم' : 'Avg Rating',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        '${ratingList.length}',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        (mutOn(17941) ? (!(isArabic)) : (isArabic)) ? 'تقييم' : 'Reviews',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
          loading: () => const SizedBox.shrink(),
          error: (_, __) => DeskLoadFailed(
            (mutOn(17942) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل التقييمات' : 'Could not load the ratings',
            onRetry: () => ref.invalidate(trainerRatingsProvider(trainerId)),
          ),
        );
  }
}
