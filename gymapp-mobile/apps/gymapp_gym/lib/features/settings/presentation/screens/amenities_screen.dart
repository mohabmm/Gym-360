import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/settings_provider.dart';
import '../../../../core/error_text.dart';

/// What was typed, one by one: «مسبح، ساونا» is two, with an Arabic or an English comma.
List<String> amenitiesTyped(String text) =>
    text.split(RegExp('[,،]')).map((name) => name.trim()).where((name) => name.isNotEmpty).toList();

class AmenitiesScreen extends ConsumerStatefulWidget {
  const AmenitiesScreen({super.key});

  @override
  ConsumerState<AmenitiesScreen> createState() => _AmenitiesScreenState();
}

class _AmenitiesScreenState extends ConsumerState<AmenitiesScreen> {
  final _addController = TextEditingController();

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  /// Reads the gym's amenities as they are now and saves what [change] makes of them. Only
  /// the amenities are sent: the server keeps what is left out, and replaces an address
  /// whole, so sending it back without its map point erased the point.
  Future<void> _save(List<String> Function(List<String> current) change) =>
      saveWholeList(ProviderScope.containerOf(context, listen: false), gymAmenitiesProvider, () => _send(change));

  Future<void> _send(List<String> Function(List<String> current) change) async {
    final apiClient = ref.read(apiClientProvider);
    final gym = ApiEndpoints.gymById(GymId(ref.read(currentGymIdProvider)));
    final current = await apiClient.get<List<String>>(
      gym,
      parser: (data) => [...?((data as Map)['amenities'] as List?)?.map((e) => e.toString())],
    );
    await apiClient.put<void>(gym, data: {'amenities': change(current)}, parser: (_) {});
  }

  Future<void> _addAmenity() async {
    final typed = amenitiesTyped(_addController.text);
    if (typed.isEmpty) return;
    try {
      await _save((current) => {...current, ...typed}.toList());
      if (mounted) _addController.clear();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _removeAmenity(String amenity) async {
    try {
      await _save((current) => current.where((a) => a != amenity).toList());
    } catch (e) {
      _showError(e);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(error))));
  }

  @override
  Widget build(BuildContext context) {
    final amenities = ref.watch(gymAmenitiesProvider);
    // Each change is made on the list the server has now: two at once would undo each other.
    final saving = ref.watch(savingWholeListProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'مرافق الصالة' : 'Gym Amenities'),
      ),
      body: TabletBody(child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _addController,
                    hint: isArabic ? 'مثال: مسبح، ساونا...' : 'e.g. Pool, Sauna...',
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.add_circle),
                  onPressed: saving ? null : _addAmenity,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          ),
          Expanded(
            child: amenities.when(
              data: (items) {
                if (items.isEmpty) {
                  return EmptyState(
                    icon: Icons.hotel_outlined,
                    title: isArabic ? 'لا توجد مرافق' : 'No amenities',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final amenity = items[index];
                    return AppCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.check_circle_outline, color: AppColors.success),
                        title: Text(amenity),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: AppColors.error),
                          onPressed: saving ? null : () => _removeAmenity(amenity),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => AppErrorWidget(
                message: isArabic ? 'خطأ في التحميل' : 'Error loading amenities',
                onRetry: () => ref.invalidate(gymAmenitiesProvider),
              ),
            ),
          ),
        ],
      )),
    );
  }
}
