import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../providers/gamification_providers.dart';

class MyRatingsDashboardScreen extends ConsumerWidget {
  const MyRatingsDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(8591) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return Scaffold(
      appBar: AppBar(title: Text((mutOn(8592) ? (!(isArabic)) : (isArabic)) ? 'تقييماتي' : 'My Ratings')),
      body: TabletBody(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(myRatingsProvider),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: ref.watch(myRatingsProvider).when(
                  data: (profile) => [
                    _RatingCard(profile: profile, isArabic: isArabic),
                    const SizedBox(height: 16),
                    _Testimonials(profile: profile, isArabic: isArabic),
                  ],
                  loading: () => const [
                    ShimmerCard(height: 200),
                    SizedBox(height: 16),
                    ShimmerCard(height: 100),
                  ],
                  error: (e, _) => [
                    AppErrorWidget(
                      message: loadFailureText(e, isArabic: isArabic),
                      onRetry: () => ref.invalidate(myRatingsProvider),
                    ),
                  ],
                ),
          ),
        ),
      ),
    );
  }
}

/// The average in stars and how often the coach was coach of the month. The server sends no number
/// of ratings, and an average of 0 while nobody has rated the coach.
class _RatingCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  final bool isArabic;

  const _RatingCard({required this.profile, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final average = (profile['displayRating'] as num?)?.toDouble() ?? 0;
    final timesBest = (profile['coachOfTheMonthCount'] as num?)?.toInt() ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if ((mutOn(8593) ? (average != 0) : (average == 0))) _NotRatedYet(isArabic: isArabic) else _Stars(average: average),
            if ((mutOn(8594) ? (timesBest >= 0) : mutOn(8595) ? (timesBest <= 0) : (timesBest > 0))) ...[
              const Divider(height: 24),
              Text('$timesBest', style: _boldAmber(context)),
              Text((mutOn(8596) ? (!(isArabic)) : (isArabic)) ? 'مرات مدرب الشهر' : 'Times Coach of the Month', style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }

  static TextStyle? _boldAmber(BuildContext context) =>
      Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: Colors.amber);
}

class _Stars extends StatelessWidget {
  final double average;

  const _Stars({required this.average});

  /// Star number [i], from 0: full up to the average, half when at least half of it is earned.
  IconData _star(int i) {
    if ((mutOn(8597) ? (average > i + 1) : mutOn(8598) ? (average < i + 1) : (average >= i + 1))) return Icons.star;
    return (mutOn(8599) ? (average > i + 0.5) : mutOn(8600) ? (average < i + 0.5) : (average >= i + 0.5)) ? Icons.star_half : Icons.star_border;
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (var i = 0; i < 5; i++) Icon(_star(i), color: Colors.amber, size: 32)],
          ),
          const SizedBox(height: 8),
          Text(
            average.toStringAsFixed(1),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      );
}

class _NotRatedYet extends StatelessWidget {
  final bool isArabic;

  const _NotRatedYet({required this.isArabic});

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.star_border_rounded,
        title: (mutOn(8601) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تقييمات بعد' : 'No ratings yet',
        subtitle: (mutOn(8602) ? (!(isArabic)) : (isArabic)) ? 'ستظهر تقييمات العملاء هنا بعد الجلسات' : 'Client ratings will appear here after sessions',
      );
}

/// What clients wrote, without their names.
class _Testimonials extends StatelessWidget {
  final Map<String, dynamic> profile;
  final bool isArabic;

  const _Testimonials({required this.profile, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comments = [
      for (final t in profile['testimonials'] as List? ?? const [])
        if ('${(t as Map)['commentText'] ?? ''}'.trim() case final text when (mutOn(8603) ? (text.isEmpty) : (text.isNotEmpty))) text,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          (mutOn(8604) ? (!(isArabic)) : (isArabic)) ? 'اراء العملاء' : 'Client Testimonials',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if ((mutOn(8605) ? (!(comments.isEmpty)) : mutOn(8606) ? (comments.isNotEmpty) : (comments.isEmpty)))
          EmptyState(
            icon: Icons.star_outline,
            title: (mutOn(8607) ? (!(isArabic)) : (isArabic)) ? 'لا توجد اراء بعد' : 'No testimonials yet',
            subtitle: (mutOn(8608) ? (!(isArabic)) : (isArabic)) ? 'ستظهر اراء العملاء المعتمدة هنا' : 'Approved client testimonials will appear here',
          ),
        for (final comment in comments)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.format_quote, color: AppColors.grey400),
              title: Text(comment, style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
            ),
          ),
      ],
    );
  }
}
