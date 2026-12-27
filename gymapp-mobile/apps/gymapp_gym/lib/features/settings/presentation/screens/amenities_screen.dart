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
    if (!mutOn(16632)) { _addController.dispose(); }
    super.dispose();
  }

  Future<void> _addAmenity() async {
    final value = _addController.text.trim();
    if ((mutOn(16633) ? (!(value.isEmpty)) : mutOn(16634) ? (value.isNotEmpty) : (value.isEmpty))) return;
    try {
      final gymId = ref.read(currentGymIdProvider);
      final apiClient = ref.read(apiClientProvider);
      final gym = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.gymById(GymId(gymId)),
        parser: (data) => data as Map<String, dynamic>,
      );
      final current =
          ((gym['amenities'] as List?) ?? []).map((e) => e.toString()).toList();
      if ((mutOn(16635) ? (!(current.contains(value))) : (current.contains(value)))) return;
      if (!mutOn(16636)) { await apiClient.put<void>(
        ApiEndpoints.gymById(GymId(gymId)),
        data: _buildUpdatePayload(gym, [...current, value]),
        parser: (_) {},
      ); }
      if (!mutOn(16637)) { ref.invalidate(gymAmenitiesProvider); }
      if (!mutOn(16638)) { _addController.clear(); }
    } catch (e) {
      if ((mutOn(16639) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16640)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    }
  }

  Map<String, dynamic> _buildUpdatePayload(
      Map<String, dynamic> gym, List<String> amenities) {
    final address = gym['address'] as Map<String, dynamic>? ?? {};
    final contact = gym['contact'] as Map<String, dynamic>? ?? {};
    return {
      'name': gym['name'],
      'description': gym['description'],
      'address': {
        'street': address['street'],
        'city': address['city'],
        'state': address['state'],
        'country': address['country'],
        'zipCode': address['zipCode'],
      },
      'contact': {
        'email': contact['email'],
        'phone': contact['phone'],
        'website': contact['website'],
      },
      'amenities': amenities,
    };
  }

  @override
  Widget build(BuildContext context) {
    final amenities = ref.watch(gymAmenitiesProvider);
    final isArabic = (mutOn(16641) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16642) ? (!(isArabic)) : (isArabic)) ? 'مرافق الصالة' : 'Gym Amenities'),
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
                    hint: (mutOn(16643) ? (!(isArabic)) : (isArabic)) ? 'مثال: مسبح، ساونا...' : 'e.g. Pool, Sauna...',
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
                if ((mutOn(16644) ? (!(items.isEmpty)) : mutOn(16645) ? (items.isNotEmpty) : (items.isEmpty))) {
                  return EmptyState(
                    icon: Icons.hotel_outlined,
                    title: (mutOn(16646) ? (!(isArabic)) : (isArabic)) ? 'لا توجد مرافق' : 'No amenities',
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
                          onPressed: () async {
                            try {
                              final gymId = ref.read(currentGymIdProvider);
                              final apiClient = ref.read(apiClientProvider);
                              final gym = await apiClient.get<Map<String, dynamic>>(
                                ApiEndpoints.gymById(GymId(gymId)),
                                parser: (data) => data as Map<String, dynamic>,
                              );
                              final current = ((gym['amenities'] as List?) ?? [])
                                  .map((e) => e.toString())
                                  .toList();
                              if (!mutOn(16647)) { await apiClient.put<void>(
                                ApiEndpoints.gymById(GymId(gymId)),
                                data: _buildUpdatePayload(
                                  gym,
                                  current.where((a) => (mutOn(16648) ? (a == amenity) : (a != amenity))).toList(),
                                ),
                                parser: (_) {},
                              ); }
                              if (!mutOn(16649)) { ref.invalidate(gymAmenitiesProvider); }
                            } catch (e) {
                              // Was silently swallowed; surface the failure so
                              // the user knows the delete didn't take (parity
                              // with the add-amenity flow).
                              if ((mutOn(16650) ? (!(context.mounted)) : (context.mounted))) {
                                if (!mutOn(16651)) { ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text((mutOn(16652) ? (!(isArabic)) : (isArabic))
                                        ? 'تعذر حذف المرفق. حاول مرة أخرى.'
                                        : 'Could not remove the amenity. Please try again.'),
                                  ),
                                ); }
                              }
                            }
                          },
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => AppErrorWidget(
                message: (mutOn(16653) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading amenities',
                onRetry: () => ref.invalidate(gymAmenitiesProvider),
              ),
            ),
          ),
        ],
      )),
    );
  }
}
