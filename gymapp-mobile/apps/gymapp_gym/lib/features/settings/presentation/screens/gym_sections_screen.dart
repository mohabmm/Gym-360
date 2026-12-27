import 'package:flutter/material.dart';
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);

    // Q31: Sections are enum (Mens/Womens/Mixed), gym-configured
    final sectionOptions = [
      {'value': 'mens', 'label': isArabic ? 'رجال' : "Men's"},
      {'value': 'womens', 'label': isArabic ? 'نساء' : "Women's"},
      {'value': 'mixed', 'label': isArabic ? 'مختلط' : 'Mixed'},
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'اقسام الصالة' : 'Gym Sections'),
      ),
      body: TabletBody(child: sectionsAsync.when(
        data: (sections) {
          final activeSections = sections;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                isArabic
                    ? 'اختر اقسام الصالة المتاحة'
                    : 'Select available gym sections',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              ...sectionOptions.map((opt) {
                final isActive = activeSections.contains(opt['value']);
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  // The card's own colour hides the switch row's press effect without this.
                  child: Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        opt['label']!,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: isActive,
                      onChanged: ref.watch(savingWholeListProvider)
                          ? null
                          // PUT replaces the whole enabled set, so send every
                          // section that should stay on after this toggle.
                          : (enabled) => _save(context, ref, {
                                ...activeSections.where((s) => s != opt['value']),
                                if (enabled) opt['value']!,
                              }),
                    ),
                  ),
                );
              }),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في التحميل' : 'Error loading sections',
          onRetry: () => ref.invalidate(gymSectionsProvider),
        ),
      )),
    );
  }

  static Future<void> _save(BuildContext context, WidgetRef ref, Set<String> open) async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(apiClientProvider);
    final path = ApiEndpoints.gymSections(GymId(ref.read(currentGymIdProvider)));
    try {
      await saveWholeList(
        ProviderScope.containerOf(context, listen: false),
        gymSectionsProvider,
        () => api.putVoid(path, data: {'sections': open.toList()}),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e, isArabic: isArabic))));
    }
  }
}
