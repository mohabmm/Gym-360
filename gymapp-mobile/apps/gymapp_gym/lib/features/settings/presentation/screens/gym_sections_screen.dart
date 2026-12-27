import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../providers/settings_provider.dart';

class GymSectionsScreen extends ConsumerWidget {
  const GymSectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sectionsAsync = ref.watch(gymSectionsProvider);
    final isArabic = (mutOn(16731) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    // Q31: Sections are enum (Mens/Womens/Mixed), gym-configured
    final sectionOptions = [
      {'value': 'mens', 'label': (mutOn(16732) ? (!(isArabic)) : (isArabic)) ? 'رجال' : "Men's"},
      {'value': 'womens', 'label': (mutOn(16733) ? (!(isArabic)) : (isArabic)) ? 'نساء' : "Women's"},
      {'value': 'mixed', 'label': (mutOn(16734) ? (!(isArabic)) : (isArabic)) ? 'مختلط' : 'Mixed'},
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16735) ? (!(isArabic)) : (isArabic)) ? 'اقسام الصالة' : 'Gym Sections'),
      ),
      body: TabletBody(child: sectionsAsync.when(
        data: (sections) {
          final activeSections = sections;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                (mutOn(16736) ? (!(isArabic)) : (isArabic))
                    ? 'اختر اقسام الصالة المتاحة'
                    : 'Select available gym sections',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              ...sectionOptions.map((opt) {
                final isActive = activeSections.contains(opt['value']);
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      opt['label']!,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: isActive,
                    onChanged: (enabled) async {
                      // PUT replaces the whole enabled set, so send every
                      // section that should stay on after this toggle.
                      final next = {...activeSections};
                      if ((mutOn(16737) ? (!(enabled)) : (enabled))) {
                        if (!mutOn(16738)) { next.add(opt['value']!); }
                      } else {
                        if (!mutOn(16739)) { next.remove(opt['value']); }
                      }
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        if (!mutOn(16740)) { await ref.read(apiClientProvider).putVoid(
                          ApiEndpoints.gymSections(
                              GymId(ref.read(currentGymIdProvider))),
                          data: {'sections': next.toList()},
                        ); }
                        if (!mutOn(16741)) { ref.invalidate(gymSectionsProvider); }
                      } catch (e) {
                        if (!mutOn(16742)) { messenger.showSnackBar(SnackBar(
                          content:
                              Text(staffErrorText(e, isArabic: isArabic)),
                        )); }
                      }
                    },
                  ),
                );
              }),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(16743) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading sections',
          onRetry: () => ref.invalidate(gymSectionsProvider),
        ),
      )),
    );
  }
}
