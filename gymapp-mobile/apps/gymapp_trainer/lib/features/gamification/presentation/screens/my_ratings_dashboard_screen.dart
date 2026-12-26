import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/gamification_providers.dart';

class MyRatingsDashboardScreen extends ConsumerWidget {
  const MyRatingsDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic =
        (mutOn(8762) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final summaryAsync = ref.watch(myRatingsSummaryProvider);
    final testimonialsAsync = ref.watch(myTestimonialsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8763) ? (!(isArabic)) : (isArabic)) ? 'تقييماتي' : 'My Ratings'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          if (!mutOn(8764)) { ref.invalidate(myRatingsSummaryProvider); }
          if (!mutOn(8765)) { ref.invalidate(myTestimonialsProvider); }
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Summary card
            summaryAsync.when(
              data: (data) {
                final avg =
                    (data['displayRating'] as num?)?.toDouble() ??
                    (data['averageRating'] as num?)?.toDouble() ?? 0.0;
                // The public profile has no ratings count today; only show
                // one when the backend sends it, instead of a false "0".
                final count = (data['totalRatings'] as num?)?.toInt();
                final coachCount =
                    (data['coachOfTheMonthCount'] as num?)?.toInt() ?? 0;

                // Hide the phantom "4.8★ with 0 تقييم" state: if no ratings
                // have been recorded yet, don't render the score block.
                // Treat both an explicit 0-count and a 0 average as "no
                // ratings" — the BE public profile doesn't always return a
                // ratings count, so `avg == 0` is our primary signal.
                if ((mutOn(8766) ? ((count ?? 0) == 0 || avg == 0) : ((mutOn(8767) ? ((count ?? 0) != 0) : ((count ?? 0) == 0)) && (mutOn(8768) ? (avg != 0) : (avg == 0))))) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(
                            Icons.star_border_rounded,
                            size: 48,
                            color: AppColors.grey400,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            (mutOn(8769) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تقييمات بعد' : 'No ratings yet',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            (mutOn(8770) ? (!(isArabic)) : (isArabic))
                                ? 'ستظهر تقييمات العملاء هنا بعد الجلسات'
                                : "Client ratings will appear here after sessions",
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.grey500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if ((mutOn(8771) ? (coachCount >= 0) : mutOn(8772) ? (coachCount <= 0) : (coachCount > 0))) ...[
                            const Divider(height: 24),
                            _StatItem(
                              value: '$coachCount',
                              label: (mutOn(8773) ? (!(isArabic)) : (isArabic))
                                  ? 'مدرب الشهر'
                                  : 'Coach of the Month',
                              color: Colors.amber,
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        // Stars display
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (i) {
                            final filled = (mutOn(8774) ? (i <= avg.floor()) : mutOn(8775) ? (i >= avg.floor()) : (i < (mutOn(8776) ? (avg.ceil()) : (avg.floor()))));
                            final half = (mutOn(8777) ? (!filled &&
                                i < avg ||
                                (avg - i) >= 0.5) : ((mutOn(8778) ? (!filled ||
                                i < avg) : ((mutOn(8779) ? (filled) : (!filled)) &&
                                (mutOn(8780) ? (i <= avg) : mutOn(8781) ? (i >= avg) : (i < avg)))) &&
                                (mutOn(8782) ? ((avg - i) > 0.5) : mutOn(8783) ? ((avg - i) < 0.5) : ((avg - i) >= 0.5))));
                            return Icon(
                              (mutOn(8784) ? (!(filled)) : (filled))
                                  ? Icons.star
                                  : (mutOn(8785) ? (!(half)) : (half))
                                      ? Icons.star_half
                                      : Icons.star_border,
                              color: Colors.amber,
                              size: 32,
                            );
                          }),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          avg.toStringAsFixed(1),
                          style:
                              theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (count != null)
                          Text(
                            '$count ${(mutOn(8787) ? (!(isArabic)) : (isArabic)) ? 'تقييم' : 'ratings'}',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: AppColors.grey500),
                          ),
                        if ((mutOn(8788) ? (coachCount >= 0) : mutOn(8789) ? (coachCount <= 0) : (coachCount > 0))) ...[
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceAround,
                            children: [
                              _StatItem(
                                value: '$coachCount',
                                label: (mutOn(8790) ? (!(isArabic)) : (isArabic))
                                    ? 'مرات مدرب الشهر'
                                    : 'Times Coach of the Month',
                                color: Colors.amber,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
              loading: () => const ShimmerCard(height: 200),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),

            // Testimonials list (anonymized, from public profile)
            Text(
              (mutOn(8791) ? (!(isArabic)) : (isArabic)) ? 'اراء العملاء' : 'Client Testimonials',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            testimonialsAsync.when(
              data: (testimonials) {
                if ((mutOn(8792) ? (!(testimonials.isEmpty)) : mutOn(8793) ? (testimonials.isNotEmpty) : (testimonials.isEmpty))) {
                  return EmptyState(
                    icon: Icons.star_outline,
                    title:
                        (mutOn(8794) ? (!(isArabic)) : (isArabic)) ? 'لا توجد اراء بعد' : 'No testimonials yet',
                    subtitle: (mutOn(8795) ? (!(isArabic)) : (isArabic))
                        ? 'ستظهر اراء العملاء المعتمدة هنا'
                        : 'Approved client testimonials will appear here',
                  );
                }

                return Column(
                  children: testimonials
                      .map((t) => _TestimonialCard(
                            testimonial: t,
                            isArabic: isArabic,
                          ))
                      .toList(),
                );
              },
              loading: () => Column(
                children: List.generate(
                  3,
                  (_) => const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: ShimmerCard(height: 100),
                  ),
                ),
              ),
              error: (e, _) => AppErrorWidget(
                message: e.toString(),
                onRetry: () => ref.invalidate(myTestimonialsProvider),
              ),
            ),
          ],
        ),
      )),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatItem({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _TestimonialCard extends StatelessWidget {
  final Map<String, dynamic> testimonial;
  final bool isArabic;

  const _TestimonialCard({required this.testimonial, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comment = testimonial['commentText'] as String? ??
        testimonial['comment'] as String? ??
        testimonial['text'] as String? ??
        '';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.format_quote, color: AppColors.grey400),
                const SizedBox(width: 8),
                Text(
                  (mutOn(8796) ? (!(isArabic)) : (isArabic)) ? 'رأي عميل' : 'Client Testimonial',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            if ((mutOn(8797) ? (!(comment.isNotEmpty)) : mutOn(8798) ? (comment.isEmpty) : (comment.isNotEmpty))) ...[
              const SizedBox(height: 8),
              Text(
                comment,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
