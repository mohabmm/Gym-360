import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/contact_buttons.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/first_login.dart';
import '../../../../core/give_first_password.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../data/coach_work.dart';
import '../providers/trainers_provider.dart';
import '../widgets/coach_work_card.dart';
import 'coach_leaves_screen.dart';

class TrainerDetailScreen extends ConsumerWidget {
  final String trainerId;

  const TrainerDetailScreen({super.key, required this.trainerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainer = ref.watch(trainerDetailProvider(trainerId));
    // Ratings live behind pt.coach_ratings: with it off the ratings route redirects
    // to the dashboard, so the action (and the request) must not exist at all.
    final ratingsOn = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptCoachRatings);
    // The same people who take a coach on.
    final mayLetGo =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.approveTrainer) ?? false;
    final canSeeRatings =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.viewTrainerRatings) ?? false;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'ملف المدرب' : 'Trainer Profile'),
        actions: [
          if (ratingsOn && canSeeRatings)
            IconButton(
              icon: const Icon(Icons.star_rate),
              onPressed: () => context.push('/gamification/ratings/$trainerId'),
              tooltip: isArabic ? 'التقييمات' : 'Ratings',
            ),
        ],
      ),
      body: TabletBody(child: trainer.when(
        data: (t) => RefreshIndicator(
          onRefresh: () {
            ref
              ..invalidate(trainerRatingsProvider(trainerId))
              ..invalidate(coachWorkProvider(trainerId));
            return ref.refresh(trainersProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _CoachCard(coach: t),
              const SizedBox(height: 16),
              CoachWorkCard(coachId: trainerId),
              const SizedBox(height: 16),
              GiveFirstPasswordButton(
                person: t,
                app: LoginApp.coach,
                refresh: (desk) => desk.invalidate(trainersProvider),
              ),
              const SizedBox(height: 16),
              if (ratingsOn) _RatingsSummary(trainerId: trainerId, isArabic: isArabic),
              if (mayLetGo && t.status?.toLowerCase() != 'pending')
                AppButton.text(
                  key: const ValueKey('open-coach-leaves'),
                  text: isArabic ? 'ساب الجيم' : 'Left the gym',
                  icon: Icons.person_off_outlined,
                  textColor: AppColors.error,
                  onPressed: () => _letGo(context, t),
                ),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في تحميل الملف' : 'Error loading profile',
          // The coach is read from the coach list: that is what failed.
          onRetry: () => ref.invalidate(trainersProvider),
        ),
      )),
    );
  }
}

/// The page of a coach who left has nothing more to show: back to the list.
Future<void> _letGo(BuildContext context, UserModel coach) async {
  final navigator = Navigator.of(context);
  final left = await navigator.push<bool>(MaterialPageRoute(builder: (_) => CoachLeavesScreen(coach: coach)));
  if (left == true && navigator.canPop()) navigator.pop();
}

/// Who the coach is: photo, name, and how to reach them.
class _CoachCard extends StatelessWidget {
  final UserModel coach;

  const _CoachCard({required this.coach});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        children: [
          AvatarWidget(
            imageUrl: coach.photoUrl,
            name: '${coach.firstName} ${coach.lastName}',
            size: 72,
          ),
          const SizedBox(height: 12),
          Text(
            '${coach.firstName} ${coach.lastName}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (coach.phone != null) ...[
            const SizedBox(height: 4),
            PhoneText(coach.phone!, style: theme.textTheme.bodySmall),
          ],
          if (coach.email.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(coach.email, style: theme.textTheme.bodySmall),
          ],
          ContactButtons(coach.phone),
        ],
      ),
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
            if (ratingList.isEmpty) return const SizedBox.shrink();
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
                        isArabic ? 'متوسط التقييم' : 'Avg Rating',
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
                        isArabic ? 'تقييم' : 'Reviews',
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
            isArabic ? 'تعذر تحميل التقييمات' : 'Could not load the ratings',
            onRetry: () => ref.invalidate(trainerRatingsProvider(trainerId)),
          ),
        );
  }
}
