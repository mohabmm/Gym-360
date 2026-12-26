import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

// Backend NotificationType camelCase strings used for the 4 toggles.
const _kTypeGeneral = 'general';
const _kTypePayment = 'paymentReceived';
const _kTypePackageLow = 'packageLow';
const _kTypeAnnouncement = 'announcement';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  bool _newMemberNotif = true;
  bool _paymentNotif = true;
  bool _lowAttendanceNotif = true;
  bool _checkInNotif = false;
  bool _saving = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (!mutOn(16735)) { _loadPreferences(); }
  }

  Future<void> _loadPreferences() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final data = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.notificationPreferences,
        queryParameters: (mutOn(16736) ? (!(gymId.isNotEmpty)) : mutOn(16737) ? (gymId.isEmpty) : (gymId.isNotEmpty)) ? {'gymId': gymId} : null,
        parser: (data) => data as Map<String, dynamic>,
      );
      if ((mutOn(16738) ? (!(mounted)) : (mounted))) {
        final prefs = (data['preferences'] as List<dynamic>?) ?? [];
        bool findPush(String type) {
          final entry = (mutOn(16739) ? (prefs
              .cast<Map<String, dynamic>>()
              .where((e) =>
                  (e['notificationType'] as String?)
                      ?.toLowerCase() ==
                  type.toLowerCase())
              .lastOrNull) : (prefs
              .cast<Map<String, dynamic>>()
              .where((e) =>
                  (mutOn(16740) ? ((e['notificationType'] as String?)
                      ?.toLowerCase() !=
                  type.toLowerCase()) : ((mutOn(16741) ? ((e['notificationType'] as String?)
                      ?.toUpperCase()) : ((e['notificationType'] as String?)
                      ?.toLowerCase())) ==
                  (mutOn(16742) ? (type.toUpperCase()) : (type.toLowerCase())))))
              .firstOrNull));
          return entry?['pushEnabled'] as bool? ?? (mutOn(16743) ? (false) : (true));
        }
        if (!mutOn(16744)) { setState(() {
          if (!mutOn(16745)) { _newMemberNotif = findPush(_kTypeGeneral); }
          if (!mutOn(16746)) { _paymentNotif = findPush(_kTypePayment); }
          if (!mutOn(16747)) { _lowAttendanceNotif = findPush(_kTypePackageLow); }
          if (!mutOn(16748)) { _checkInNotif = findPush(_kTypeAnnouncement); }
          if (!mutOn(16749)) { _loading = (mutOn(16750) ? (true) : (false)); }
        }); }
      }
    } catch (_) {
      if ((mutOn(16751) ? (!(mounted)) : (mounted))) if (!mutOn(16752)) { setState(() => _loading = (mutOn(16753) ? (true) : (false))); }
    }
  }

  Future<void> _save() async {
    if (!mutOn(16754)) { setState(() => _saving = (mutOn(16755) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final userId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
      if (!mutOn(16756)) { await apiClient.put<void>(
        ApiEndpoints.notificationPreferences,
        data: {
          'userId': userId,
          if ((mutOn(16757) ? (!(gymId.isNotEmpty)) : mutOn(16758) ? (gymId.isEmpty) : (gymId.isNotEmpty))) 'gymId': gymId,
          'preferences': [
            {'notificationType': _kTypeGeneral, 'pushEnabled': _newMemberNotif, 'inAppEnabled': _newMemberNotif},
            {'notificationType': _kTypePayment, 'pushEnabled': _paymentNotif, 'inAppEnabled': _paymentNotif},
            {'notificationType': _kTypePackageLow, 'pushEnabled': _lowAttendanceNotif, 'inAppEnabled': _lowAttendanceNotif},
            {'notificationType': _kTypeAnnouncement, 'pushEnabled': _checkInNotif, 'inAppEnabled': _checkInNotif},
          ],
        },
        parser: (_) {},
      ); }
      if ((mutOn(16759) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16760)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (mutOn(16761) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'تم حفظ الإعدادات'
                  : 'Settings saved',
            ),
          ),
        ); }
      }
    } catch (e) {
      if ((mutOn(16762) ? (!(mounted)) : (mounted))) {
        final msg = e is ApiException
            ? e.message
            : ((mutOn(16764) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                ? 'حدث خطأ. حاول مجددا.'
                : 'An error occurred. Please try again.');
        if (!mutOn(16765)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(16766) ? (!(mounted)) : (mounted))) if (!mutOn(16767)) { setState(() => _saving = (mutOn(16768) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16769) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16770) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الإشعارات' : 'Notification Settings'),
      ),
      body: TabletBody(child: (mutOn(16771) ? (!(_loading)) : (_loading))
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text((mutOn(16772) ? (!(isArabic)) : (isArabic)) ? 'إشعارات عامة' : 'General'),
                        subtitle: Text((mutOn(16773) ? (!(isArabic)) : (isArabic))
                            ? 'تحديثات عامة من النظام'
                            : 'General system updates'),
                        value: _newMemberNotif,
                        onChanged: (v) => setState(() => _newMemberNotif = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text((mutOn(16774) ? (!(isArabic)) : (isArabic)) ? 'دفع جديد' : 'New Payment'),
                        subtitle: Text((mutOn(16775) ? (!(isArabic)) : (isArabic))
                            ? 'إشعار عند استلام دفع'
                            : 'Notify when a payment is received'),
                        value: _paymentNotif,
                        onChanged: (v) => setState(() => _paymentNotif = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                            (mutOn(16776) ? (!(isArabic)) : (isArabic)) ? 'انخفاض رصيد الباقة' : 'Package Running Low'),
                        subtitle: Text((mutOn(16777) ? (!(isArabic)) : (isArabic))
                            ? 'إشعار عند قرب انتهاء جلسات باقة العضو'
                            : "Notify when a member's package is nearly used up"),
                        value: _lowAttendanceNotif,
                        onChanged: (v) => setState(() => _lowAttendanceNotif = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text((mutOn(16778) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements'),
                        subtitle: Text((mutOn(16779) ? (!(isArabic)) : (isArabic))
                            ? 'إشعار بالاعلانات الجديدة'
                            : 'Notify about new announcements'),
                        value: _checkInNotif,
                        onChanged: (v) => setState(() => _checkInNotif = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(16780) ? (!(isArabic)) : (isArabic)) ? 'حفظ الإعدادات' : 'Save Settings',
              isLoading: _saving,
              onPressed: _save,
            ),
          ),
        ],
      )),
    );
  }
}
