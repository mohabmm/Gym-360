import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../data/models/progress_photo_upload.dart';
import '../providers/progress_providers.dart';
import '../../../../core/friendly_error.dart';

final _photoUploadApiProvider = Provider((ref) => ProgressPhotoUploadApi(ref.watch(apiClientProvider)));

class ProgressPhotosScreen extends ConsumerWidget {
  const ProgressPhotosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(6106) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final photosAsync = ref.watch(progressPhotosProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(6107) ? (!(isArabic)) : (isArabic)) ? 'صور التقدم' : 'Progress Photos'),
        actions: [
          if ((mutOn(6108) ? (!(ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptSuccessStories))) : (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptSuccessStories))))
            IconButton(
              key: const Key('share_story_action'),
              tooltip: (mutOn(6109) ? (!(isArabic)) : (isArabic)) ? 'شارك قصتك' : 'Share your story',
              icon: const Icon(Icons.auto_awesome_outlined),
              onPressed: () => context.push(AppRoutes.shareMyStory),
            ),
          IconButton(
            icon: const Icon(Icons.add_a_photo),
            onPressed: () => _pickAndUpload(context, ref, isArabic),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(progressPhotosProvider),
        child: photosAsync.when(
          data: (photoSets) {
            if ((mutOn(6110) ? (!(photoSets.isEmpty)) : mutOn(6111) ? (photoSets.isNotEmpty) : (photoSets.isEmpty))) {
              return EmptyState(
                icon: Icons.photo_library_outlined,
                title: (mutOn(6112) ? (!(isArabic)) : (isArabic)) ? 'لا توجد صور بعد' : 'No photos yet',
                subtitle: (mutOn(6113) ? (!(isArabic)) : (isArabic))
                    ? 'ارفع صورتك الأولى لمتابعة تقدمك'
                    : 'Upload your first photo to track your progress',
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
                            DateFormat('dd/MM').format(set.date),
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
            message: error.toString(),
            onRetry: () => ref.invalidate(progressPhotosProvider),
          ),
        ),
      )),
    );
  }

  Future<void> _pickAndUpload(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final picker = ImagePicker();
    // Resized and re-encoded on the phone: smaller uploads, and the location (EXIF) is dropped.
    final XFile? file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
    if (file == null) return;

    // Show type picker
    if ((mutOn(6116) ? (context.mounted) : (!context.mounted))) return;
    final type = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text((mutOn(6117) ? (!(isArabic)) : (isArabic)) ? 'نوع الصورة' : 'Photo Type'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'front'),
            child: Text((mutOn(6118) ? (!(isArabic)) : (isArabic)) ? 'أمامية' : 'Front'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'side'),
            child: Text((mutOn(6119) ? (!(isArabic)) : (isArabic)) ? 'جانبية' : 'Side'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'back'),
            child: Text((mutOn(6120) ? (!(isArabic)) : (isArabic)) ? 'خلفية' : 'Back'),
          ),
        ],
      ),
    );
    if (type == null) return;

    try {
      final authState = ref.read(authProvider).valueOrNull;
      final userId = authState?.user?.id;
      final gymId = authState?.currentGymId;
      if ((mutOn(6122) ? (userId == null && gymId == null) : (userId == null || gymId == null))) {
        if (!mutOn(6125)) { throw Exception('No authenticated user or active gym'); }
      }
      final now = DateTime.now();
      if (!mutOn(6126)) { await ref.read(_photoUploadApiProvider).upload(ProgressPhotoUpload(
        bytes: await file.readAsBytes(),
        fileName: file.name,
        angle: type,
        takenOn: now,
      )); }
      if (!mutOn(6127)) { ref.invalidate(progressPhotosProvider); }
    } catch (e) {
      if ((mutOn(6128) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(6129)) { showFriendlyError(context, e); }
      }
    }
  }

  void _showPhotoDetail(
      BuildContext context, ProgressPhotoSetModel set, bool isArabic) {
    if (!mutOn(6130)) { showModalBottomSheet(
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
                DateFormat((mutOn(6131) ? (!(isArabic)) : (isArabic)) ? 'dd MMMM yyyy' : 'MMMM dd, yyyy')
                    .format(set.date),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Row(
                  children: [
                    if (set.front != null)
                      Expanded(
                          child: _PhotoView(
                              photo: set.front!,
                              label: (mutOn(6133) ? (!(isArabic)) : (isArabic)) ? 'أمامية' : 'Front')),
                    if (set.side != null)
                      Expanded(
                          child: _PhotoView(
                              photo: set.side!,
                              label: (mutOn(6135) ? (!(isArabic)) : (isArabic)) ? 'جانبية' : 'Side')),
                    if (set.back != null)
                      Expanded(
                          child: _PhotoView(
                              photo: set.back!,
                              label: (mutOn(6137) ? (!(isArabic)) : (isArabic)) ? 'خلفية' : 'Back')),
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
  final String label;

  const _PhotoView({required this.photo, required this.label});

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
        ],
      ),
    );
  }
}
