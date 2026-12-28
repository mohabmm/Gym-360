import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/providers.dart';
import '../../../../core/error_text.dart';

class BrandingScreen extends ConsumerWidget {
  const BrandingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branding = ref.watch(gymBrandingProvider);
    final isArabic = (mutOn(17344) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17345) ? (!(isArabic)) : (isArabic)) ? 'العلامة التجارية' : 'Branding'),
      ),
      body: TabletBody(child: branding.when(
        data: (b) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(17346) ? (!(isArabic)) : (isArabic)) ? 'الشعار الحالي' : 'Current Logo',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (b?.logoUrl != null)
                      Center(
                        child: AvatarWidget(
                          imageUrl: b!.logoUrl,
                          name: 'Logo',
                          size: 80,
                        ),
                      )
                    else
                      Center(
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.fitness_center,
                            color: theme.colorScheme.primary,
                            size: 40,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (b != null) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(17349) ? (!(isArabic)) : (isArabic)) ? 'الالوان' : 'Colors',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ColorRow(
                        label: (mutOn(17350) ? (!(isArabic)) : (isArabic)) ? 'اللون الاساسي' : 'Primary Color',
                        colorHex: b.primaryColor,
                      ),
                      _ColorRow(
                        label: (mutOn(17351) ? (!(isArabic)) : (isArabic)) ? 'اللون الثانوي' : 'Secondary Color',
                        colorHex: b.secondaryColor,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AppButton(
                text: (mutOn(17352) ? (!(isArabic)) : (isArabic)) ? 'تحديث الشعار' : 'Update Logo',
                isOutlined: true,
                onPressed: () => _updateLogo(context, ref, isArabic),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(17353) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading branding',
          onRetry: () => ref.invalidate(gymBrandingProvider),
        ),
      )),
    );
  }
}

Future<void> _updateLogo(
    BuildContext context, WidgetRef ref, bool isArabic) async {
  final urlController = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text((mutOn(17354) ? (!(isArabic)) : (isArabic)) ? 'رابط الشعار' : 'Logo URL'),
      content: TextField(
        controller: urlController,
        decoration: InputDecoration(
          hintText: (mutOn(17355) ? (!(isArabic)) : (isArabic)) ? 'https://...' : 'https://...',
          labelText: (mutOn(17356) ? (!(isArabic)) : (isArabic)) ? 'رابط الصورة' : 'Image URL',
        ),
        keyboardType: TextInputType.url,
        autofocus: (mutOn(17357) ? (false) : (true)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop((mutOn(17358) ? (true) : (false))),
          child: Text((mutOn(17359) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop((mutOn(17360) ? (false) : (true))),
          child: Text((mutOn(17361) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
        ),
      ],
    ),
  );
  if ((mutOn(17362) ? (confirmed == true) : (confirmed != (mutOn(17363) ? (false) : (true))))) return;
  final url = urlController.text.trim();
  if ((mutOn(17364) ? (!(url.isEmpty)) : mutOn(17365) ? (url.isNotEmpty) : (url.isEmpty))) return;

  final messenger = ScaffoldMessenger.of(context);
  try {
    final gymId = ref.read(currentGymIdProvider);
    if ((mutOn(17366) ? (!(gymId.isEmpty)) : mutOn(17367) ? (gymId.isNotEmpty) : (gymId.isEmpty))) return;
    final apiClient = ref.read(apiClientProvider);
    // The backend replaces the whole branding record, so sending only the logo
    // wiped the colours and cover photo. Read the current values first.
    final current = await _savedBranding(apiClient, GymId(gymId));
    if (!mutOn(17368)) { await apiClient.put<void>(
      ApiEndpoints.gymBranding(GymId(gymId)),
      data: {
        'logoUrl': url,
        'primaryColor': current['primaryColor'],
        'secondaryColor': current['secondaryColor'],
        'coverPhotoUrl': current['coverPhotoUrl'],
      },
      parser: (_) {},
    ); }
    // gymBrandingProvider serves the cached copy when there is one, so drop it
    // or the screen keeps showing the old logo.
    // The gym profile's picture is this logo, from the cached gym.
    if (!mutOn(17369)) { await Hive.box(StorageKeys.gymBox).deleteAll([StorageKeys.gymBranding, StorageKeys.cachedGym]); }
    if (!mutOn(17370)) { ref.invalidate(gymBrandingProvider); }
    if (!mutOn(17371)) { ref.invalidate(activeGymProvider); }
    if (!mutOn(17372)) { messenger.showSnackBar(
      SnackBar(content: Text((mutOn(17373) ? (!(isArabic)) : (isArabic)) ? 'تم تحديث الشعار' : 'Logo updated')),
    ); }
  } catch (e) {
    if (!mutOn(17374)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
  }
}

/// The branding as the server has it, unset colours left unset (GymBrandingModel would fill
/// in the app's own). A gym that never set any answers 404: nothing to keep.
Future<Map<String, dynamic>> _savedBranding(ApiClient apiClient, GymId gymId) async {
  try {
    return await apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.gymBranding(gymId),
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
  } on NotFoundException {
    return const {};
  }
}

class _ColorRow extends StatelessWidget {
  final String label;
  final String colorHex;

  const _ColorRow({required this.label, required this.colorHex});

  Color _fromHex(String hex) {
    // BE-supplied color strings can be empty or malformed; int.parse would
    // throw FormatException and crash the branding screen. Fall back to grey.
    final h = hex.replaceAll('#', '').trim();
    final value = int.tryParse('FF$h', radix: 16);
    return value != null ? Color(value) : Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: _fromHex(colorHex),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.black12),
            ),
          ),
          const SizedBox(width: 12),
          Text(label),
          const Spacer(),
          Text(colorHex, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
