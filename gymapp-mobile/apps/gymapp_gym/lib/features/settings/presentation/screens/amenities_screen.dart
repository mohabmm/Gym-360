import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/settings_provider.dart';
import '../../../../core/error_text.dart';

class AmenitiesScreen extends ConsumerStatefulWidget {
  const AmenitiesScreen({super.key});

  @override
  ConsumerState<AmenitiesScreen> createState() => _AmenitiesScreenState();
}

class _AmenitiesScreenState extends ConsumerState<AmenitiesScreen> {
  final _addController = TextEditingController();

  @override
  void dispose() {
    if (!mutOn(16887)) { _addController.dispose(); }
    super.dispose();
  }

  /// Reads the gym's amenities as they are now and saves what [change] makes of them. Only
  /// the amenities are sent: the server keeps what is left out, and replaces an address
  /// whole, so sending it back without its map point erased the point.
  Future<void> _save(List<String> Function(List<String> current) change) async {
    final apiClient = ref.read(apiClientProvider);
    final gym = ApiEndpoints.gymById(GymId(ref.read(currentGymIdProvider)));
    final current = await apiClient.get<List<String>>(
      gym,
      parser: (data) => [...?((data as Map)['amenities'] as List?)?.map((e) => e.toString())],
    );
    if (!mutOn(16888)) { await apiClient.put<void>(gym, data: {'amenities': change(current)}, parser: (_) {}); }
    if (!mutOn(16889)) { ref.invalidate(gymAmenitiesProvider); }
  }

  Future<void> _addAmenity() async {
    final value = _addController.text.trim();
    if ((mutOn(16890) ? (!(value.isEmpty)) : mutOn(16891) ? (value.isNotEmpty) : (value.isEmpty))) return;
    try {
      if (!mutOn(16892)) { await _save((current) => (mutOn(16893) ? (!(current.contains(value))) : (current.contains(value))) ? current : [...current, value]); }
      if (!mutOn(16894)) { _addController.clear(); }
    } catch (e) {
      if (!mutOn(16895)) { _showError(e); }
    }
  }

  Future<void> _removeAmenity(String amenity) async {
    try {
      if (!mutOn(16896)) { await _save((current) => current.where((a) => (mutOn(16897) ? (a == amenity) : (a != amenity))).toList()); }
    } catch (e) {
      if (!mutOn(16898)) { _showError(e); }
    }
  }

  void _showError(Object error) {
    if ((mutOn(16899) ? (mounted) : (!mounted))) return;
    if (!mutOn(16900)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(error)))); }
  }

  @override
  Widget build(BuildContext context) {
    final amenities = ref.watch(gymAmenitiesProvider);
    final isArabic = (mutOn(16901) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16902) ? (!(isArabic)) : (isArabic)) ? 'مرافق الصالة' : 'Gym Amenities'),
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
                    hint: (mutOn(16903) ? (!(isArabic)) : (isArabic)) ? 'مثال: مسبح، ساونا...' : 'e.g. Pool, Sauna...',
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.add_circle),
                  onPressed: _addAmenity,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          ),
          Expanded(
            child: amenities.when(
              data: (items) {
                if ((mutOn(16904) ? (!(items.isEmpty)) : mutOn(16905) ? (items.isNotEmpty) : (items.isEmpty))) {
                  return EmptyState(
                    icon: Icons.hotel_outlined,
                    title: (mutOn(16906) ? (!(isArabic)) : (isArabic)) ? 'لا توجد مرافق' : 'No amenities',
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
                          onPressed: () => _removeAmenity(amenity),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => AppErrorWidget(
                message: (mutOn(16907) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading amenities',
                onRetry: () => ref.invalidate(gymAmenitiesProvider),
              ),
            ),
          ),
        ],
      )),
    );
  }
}
