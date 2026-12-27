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
    if (!mutOn(16824)) { _loadPreferences(); }
  }

  Future<void> _loadPreferences() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final data = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.notificationPreferences,
        queryParameters: (mutOn(16825) ? (!(gymId.isNotEmpty)) : mutOn(16826) ? (gymId.isEmpty) : (gymId.isNotEmpty)) ? {'gymId': gymId} : null,
        parser: (data) => data as Map<String, dynamic>,
      );
      if ((mutOn(16827) ? (!(mounted)) : (mounted))) {
        final prefs = (data['preferences'] as List<dynamic>?) ?? [];
        bool findPush(String type) {
          final entry = (mutOn(16828) ? (prefs
              .cast<Map<String, dynamic>>()
              .where((e) =>
                  (e['notificationType'] as String?)
                      ?.toLowerCase() ==
                  type.toLowerCase())
              .lastOrNull) : (prefs
              .cast<Map<String, dynamic>>()
              .where((e) =>
                  (mutOn(16829) ? ((e['notificationType'] as String?)
                      ?.toLowerCase() !=
                  type.toLowerCase()) : ((mutOn(16830) ? ((e['notificationType'] as String?)
                      ?.toUpperCase()) : ((e['notificationType'] as String?)
                      ?.toLowerCase())) ==
                  (mutOn(16831) ? (type.toUpperCase()) : (type.toLowerCase())))))
              .firstOrNull));
          return entry?['pushEnabled'] as bool? ?? (mutOn(16832) ? (false) : (true));
        }
        if (!mutOn(16833)) { setState(() {
          if (!mutOn(16834)) { _newMemberNotif = findPush(_kTypeGeneral); }
          if (!mutOn(16835)) { _paymentNotif = findPush(_kTypePayment); }
          if (!mutOn(16836)) { _lowAttendanceNotif = findPush(_kTypePackageLow); }
          if (!mutOn(16837)) { _checkInNotif = findPush(_kTypeAnnouncement); }
          if (!mutOn(16838)) { _loading = (mutOn(16839) ? (true) : (false)); }
        }); }
      }
    } catch (_) {
      if ((mutOn(16840) ? (!(mounted)) : (mounted))) if (!mutOn(16841)) { setState(() => _loading = (mutOn(16842) ? (true) : (false))); }
    }
  }

  Future<void> _save() async {
    if (!mutOn(16843)) { setState(() => _saving = (mutOn(16844) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final userId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
      if (!mutOn(16845)) { await apiClient.put<void>(
        ApiEndpoints.notificationPreferences,
        data: {
          'userId': userId,
          if ((mutOn(16846) ? (!(gymId.isNotEmpty)) : mutOn(16847) ? (gymId.isEmpty) : (gymId.isNotEmpty))) 'gymId': gymId,
          'preferences': [
            {'notificationType': _kTypeGeneral, 'pushEnabled': _newMemberNotif, 'inAppEnabled': _newMemberNotif},
            {'notificationType': _kTypePayment, 'pushEnabled': _paymentNotif, 'inAppEnabled': _paymentNotif},
            {'notificationType': _kTypePackageLow, 'pushEnabled': _lowAttendanceNotif, 'inAppEnabled': _lowAttendanceNotif},
            {'notificationType': _kTypeAnnouncement, 'pushEnabled': _checkInNotif, 'inAppEnabled': _checkInNotif},
          ],
        },
        parser: (_) {},
      ); }
      if ((mutOn(16848) ? (!(mounted)) : (mounted))) {
        if (!mutOn(16849)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (mutOn(16850) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'تم حفظ الإعدادات'
                  : 'Settings saved',
            ),
          ),
        ); }
      }
    } catch (e) {
      if ((mutOn(16851) ? (!(mounted)) : (mounted))) {
        final msg = e is ApiException
            ? e.message
            : ((mutOn(16853) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                ? 'حدث خطأ. حاول مجددا.'
                : 'An error occurred. Please try again.');
        if (!mutOn(16854)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(16855) ? (!(mounted)) : (mounted))) if (!mutOn(16856)) { setState(() => _saving = (mutOn(16857) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16858) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16859) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الإشعارات' : 'Notification Settings'),
      ),
      body: TabletBody(child: (mutOn(16860) ? (!(_loading)) : (_loading))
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
                        title: Text((mutOn(16861) ? (!(isArabic)) : (isArabic)) ? 'إشعارات عامة' : 'General'),
                        subtitle: Text((mutOn(16862) ? (!(isArabic)) : (isArabic))
                            ? 'تحديثات عامة من النظام'
                            : 'General system updates'),
                        value: _newMemberNotif,
                        onChanged: (v) => setState(() => _newMemberNotif = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text((mutOn(16863) ? (!(isArabic)) : (isArabic)) ? 'دفع جديد' : 'New Payment'),
                        subtitle: Text((mutOn(16864) ? (!(isArabic)) : (isArabic))
                            ? 'إشعار عند استلام دفع'
                            : 'Notify when a payment is received'),
                        value: _paymentNotif,
                        onChanged: (v) => setState(() => _paymentNotif = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                            (mutOn(16865) ? (!(isArabic)) : (isArabic)) ? 'انخفاض رصيد الباقة' : 'Package Running Low'),
                        subtitle: Text((mutOn(16866) ? (!(isArabic)) : (isArabic))
                            ? 'إشعار عند قرب انتهاء جلسات باقة العضو'
                            : "Notify when a member's package is nearly used up"),
                        value: _lowAttendanceNotif,
                        onChanged: (v) => setState(() => _lowAttendanceNotif = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text((mutOn(16867) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements'),
                        subtitle: Text((mutOn(16868) ? (!(isArabic)) : (isArabic))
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
              text: (mutOn(16869) ? (!(isArabic)) : (isArabic)) ? 'حفظ الإعدادات' : 'Save Settings',
              isLoading: _saving,
              onPressed: _save,
            ),
          ),
        ],
      )),
    );
  }
}
