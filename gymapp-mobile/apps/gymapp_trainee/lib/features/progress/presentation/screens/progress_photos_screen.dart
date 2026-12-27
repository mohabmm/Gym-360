import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/progress_providers.dart';
import '../../../../core/friendly_error.dart';
import '../widgets/add_progress_photo.dart';

class ProgressPhotosScreen extends ConsumerWidget {
  const ProgressPhotosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5861) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final photosAsync = ref.watch(progressPhotosProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(5862) ? (!(isArabic)) : (isArabic)) ? 'صور التقدم' : 'Progress Photos'),
        actions: [
          if ((mutOn(5863) ? (!(ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptSuccessStories))) : (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptSuccessStories))))
            IconButton(
              key: const Key('share_story_action'),
              tooltip: (mutOn(5864) ? (!(isArabic)) : (isArabic)) ? 'شارك قصتك' : 'Share your story',
              icon: const Icon(Icons.auto_awesome_outlined),
              onPressed: () => context.push(AppRoutes.shareMyStory),
            ),
          IconButton(
            icon: const Icon(Icons.add_a_photo),
            tooltip: (mutOn(5865) ? (!(isArabic)) : (isArabic)) ? 'ضيف صورة' : 'Add a photo',
            onPressed: () => addProgressPhoto(context),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(progressPhotosProvider),
        child: photosAsync.when(
          data: (photoSets) {
            if ((mutOn(5866) ? (!(photoSets.isEmpty)) : mutOn(5867) ? (photoSets.isNotEmpty) : (photoSets.isEmpty))) {
              return EmptyState(
                icon: Icons.photo_library_outlined,
                title: (mutOn(5868) ? (!(isArabic)) : (isArabic)) ? 'لا توجد صور بعد' : 'No photos yet',
                subtitle: (mutOn(5869) ? (!(isArabic)) : (isArabic))
                    ? 'ارفع صورتك الأولى لمتابعة تقدمك'
                    : 'Upload your first photo to track your progress',
                actionLabel: (mutOn(5870) ? (!(isArabic)) : (isArabic)) ? 'ضيف أول صورة' : 'Add the first photo',
                onAction: () => addProgressPhoto(context),
              );
            }
            return GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: context.gridColumns(phone: 3, tablet: 5, largeTablet: 6),
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
              ),
              itemCount: photoSets.length,
              itemBuilder: (context, index) {
                final set = photoSets[index];
                final photo = set.front ?? set.side ?? set.back;
                if (photo == null) return const SizedBox.shrink();

                return GestureDetector(
                  onTap: () => _showPhotoDetail(context, set, isArabic),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AuthImage(
                          client: ref.read(apiClientProvider),
                          url: photo.thumbnailUrl ?? photo.imageUrl,
                        ),
                        Positioned(
                          bottom: 4,
                          left: 4,
                          right: 4,
                          child: Text(
                            DateFormat((mutOn(5872) ? (set.date.year != DateTime.now().year) : (set.date.year == DateTime.now().year)) ? 'dd/MM' : 'dd/MM/yyyy').format(set.date),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              shadows: [
                                Shadow(
                                    color: Colors.black,
                                    offset: Offset(0, 1),
                                    blurRadius: 2),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => AppErrorWidget(
            message: friendlyError(error, isArabic: isArabic),
            onRetry: () => ref.invalidate(progressPhotosProvider),
          ),
        ),
      )),
    );
  }

  void _showPhotoDetail(
      BuildContext context, ProgressPhotoSetModel set, bool isArabic) {
    if (!mutOn(5873)) { showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PhotoDetailSheet(set: set, isArabic: isArabic),
    ); }
  }
}

class _PhotoDetailSheet extends StatelessWidget {
  final ProgressPhotoSetModel set;
  final bool isArabic;

  const _PhotoDetailSheet({required this.set, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, scrollController) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                DateFormatter.formatLong(set.date, locale: (mutOn(5874) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Row(
                  children: [
                    for (final (angle, ar, en) in photoAngles)
                      if (switch (angle) { 'side' => set.side, 'back' => set.back, _ => set.front } case final photo?)
                        Expanded(child: _PhotoView(photo: photo, day: set.date, label: (mutOn(5875) ? (!(isArabic)) : (isArabic)) ? ar : en, isArabic: isArabic)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PhotoView extends ConsumerWidget {
  final ProgressPhotoModel photo;
  final DateTime day;
  final String label;
  final bool isArabic;

  const _PhotoView({required this.photo, required this.day, required this.label, required this.isArabic});

  /// The sheet shows one day's photos as they were: once one changes, back to the list.
  Future<void> _closeAfter(BuildContext context, Future<bool> change) async {
    if ((mutOn(5876) ? (await change || context.mounted) : (await change && context.mounted))) if (!mutOn(5877)) { Navigator.pop(context); }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AuthImage(
                client: ref.read(apiClientProvider),
                url: photo.imageUrl,
                width: double.infinity,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Wrap(alignment: WrapAlignment.center, children: [
            IconButton(
              tooltip: (mutOn(5878) ? (!(isArabic)) : (isArabic)) ? 'عدّل يوم الصورة' : 'Change the day',
              icon: const Icon(Icons.edit_calendar_outlined),
              onPressed: () => _closeAfter(context, changeProgressPhotoDay(context, photo, day)),
            ),
            IconButton(
              tooltip: (mutOn(5879) ? (!(isArabic)) : (isArabic)) ? 'امسح الصورة' : 'Delete the photo',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _closeAfter(context, deleteProgressPhoto(context, photo)),
            ),
          ]),
        ],
      ),
    );
  }
}
