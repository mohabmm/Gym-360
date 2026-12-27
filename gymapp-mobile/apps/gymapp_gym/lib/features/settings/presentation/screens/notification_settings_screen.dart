import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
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

  /// The saved settings did not load: the switches would be made up, and saving would write
  /// them over the real ones.
  bool _failed = false;

  /// Quiet hours are set elsewhere; the server clears them when a save leaves them out.
  Map<String, dynamic> _quietHours = const {};

  @override
  void initState() {
    super.initState();
    if (!mutOn(17084)) { _loadPreferences(); }
  }

  void _retry() {
    if (!mutOn(17085)) { setState(() {
      if (!mutOn(17086)) { _loading = (mutOn(17087) ? (false) : (true)); }
      if (!mutOn(17088)) { _failed = (mutOn(17089) ? (true) : (false)); }
    }); }
    if (!mutOn(17090)) { _loadPreferences(); }
  }

  Future<void> _loadPreferences() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final data = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.notificationPreferences,
        queryParameters: (mutOn(17091) ? (!(gymId.isNotEmpty)) : mutOn(17092) ? (gymId.isEmpty) : (gymId.isNotEmpty)) ? {'gymId': gymId} : null,
        parser: (data) => data as Map<String, dynamic>,
      );
      if ((mutOn(17093) ? (!(mounted)) : (mounted))) {
        final prefs = (data['preferences'] as List<dynamic>?) ?? [];
        bool findPush(String type) {
          final entry = (mutOn(17094) ? (prefs
              .cast<Map<String, dynamic>>()
              .where((e) =>
                  (e['notificationType'] as String?)
                      ?.toLowerCase() ==
                  type.toLowerCase())
              .lastOrNull) : (prefs
              .cast<Map<String, dynamic>>()
              .where((e) =>
                  (mutOn(17095) ? ((e['notificationType'] as String?)
                      ?.toLowerCase() !=
                  type.toLowerCase()) : ((mutOn(17096) ? ((e['notificationType'] as String?)
                      ?.toUpperCase()) : ((e['notificationType'] as String?)
                      ?.toLowerCase())) ==
                  (mutOn(17097) ? (type.toUpperCase()) : (type.toLowerCase())))))
              .firstOrNull));
          return entry?['pushEnabled'] as bool? ?? (mutOn(17098) ? (false) : (true));
        }
        if (!mutOn(17099)) { setState(() {
          if (!mutOn(17100)) { _newMemberNotif = findPush(_kTypeGeneral); }
          if (!mutOn(17101)) { _paymentNotif = findPush(_kTypePayment); }
          if (!mutOn(17102)) { _lowAttendanceNotif = findPush(_kTypePackageLow); }
          if (!mutOn(17103)) { _checkInNotif = findPush(_kTypeAnnouncement); }
          if (!mutOn(17104)) { _quietHours = {
            for (final key in const ['quietHoursStart', 'quietHoursEnd'])
              if (data[key] != null) key: data[key],
          }; }
          if (!mutOn(17106)) { _loading = (mutOn(17107) ? (true) : (false)); }
        }); }
      }
    } catch (_) {
      if ((mutOn(17108) ? (!(mounted)) : (mounted))) {
        if (!mutOn(17109)) { setState(() {
          if (!mutOn(17110)) { _loading = (mutOn(17111) ? (true) : (false)); }
          if (!mutOn(17112)) { _failed = (mutOn(17113) ? (false) : (true)); }
        }); }
      }
    }
  }

  Future<void> _save() async {
    if (!mutOn(17114)) { setState(() => _saving = (mutOn(17115) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final userId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
      if (!mutOn(17116)) { await apiClient.put<void>(
        ApiEndpoints.notificationPreferences,
        data: {
          'userId': userId,
          if ((mutOn(17117) ? (!(gymId.isNotEmpty)) : mutOn(17118) ? (gymId.isEmpty) : (gymId.isNotEmpty))) 'gymId': gymId,
          ..._quietHours,
          'preferences': [
            {'notificationType': _kTypeGeneral, 'pushEnabled': _newMemberNotif, 'inAppEnabled': _newMemberNotif},
            {'notificationType': _kTypePayment, 'pushEnabled': _paymentNotif, 'inAppEnabled': _paymentNotif},
            {'notificationType': _kTypePackageLow, 'pushEnabled': _lowAttendanceNotif, 'inAppEnabled': _lowAttendanceNotif},
            {'notificationType': _kTypeAnnouncement, 'pushEnabled': _checkInNotif, 'inAppEnabled': _checkInNotif},
          ],
        },
        parser: (_) {},
      ); }
      if ((mutOn(17119) ? (!(mounted)) : (mounted))) {
        if (!mutOn(17120)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (mutOn(17121) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'))
                  ? 'تم حفظ الإعدادات'
                  : 'Settings saved',
            ),
          ),
        ); }
      }
    } catch (e) {
      if ((mutOn(17122) ? (!(mounted)) : (mounted))) {
        final msg = staffErrorText(
          e,
          isArabic: (mutOn(17123) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')),
        );
        if (!mutOn(17124)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(17125) ? (!(mounted)) : (mounted))) if (!mutOn(17126)) { setState(() => _saving = (mutOn(17127) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(17128) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17129) ? (!(isArabic)) : (isArabic)) ? 'إعدادات الإشعارات' : 'Notification Settings'),
      ),
      body: TabletBody(child: (mutOn(17130) ? (!(_loading)) : (_loading))
          ? const Center(child: CircularProgressIndicator())
          : (mutOn(17131) ? (!(_failed)) : (_failed))
          ? AppErrorWidget(
              message: (mutOn(17132) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading settings',
              onRetry: _retry,
            )
          : Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  // The card's own colour hides the rows' press effect without this.
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text((mutOn(17133) ? (!(isArabic)) : (isArabic)) ? 'إشعارات عامة' : 'General'),
                          subtitle: Text((mutOn(17134) ? (!(isArabic)) : (isArabic))
                              ? 'تحديثات عامة من النظام'
                              : 'General system updates'),
                          value: _newMemberNotif,
                          onChanged: (v) => setState(() => _newMemberNotif = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text((mutOn(17135) ? (!(isArabic)) : (isArabic)) ? 'دفع جديد' : 'New Payment'),
                          subtitle: Text((mutOn(17136) ? (!(isArabic)) : (isArabic))
                              ? 'إشعار عند استلام دفع'
                              : 'Notify when a payment is received'),
                          value: _paymentNotif,
                          onChanged: (v) => setState(() => _paymentNotif = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                              (mutOn(17137) ? (!(isArabic)) : (isArabic)) ? 'انخفاض رصيد الباقة' : 'Package Running Low'),
                          subtitle: Text((mutOn(17138) ? (!(isArabic)) : (isArabic))
                              ? 'إشعار عند قرب انتهاء جلسات باقة العضو'
                              : "Notify when a member's package is nearly used up"),
                          value: _lowAttendanceNotif,
                          onChanged: (v) => setState(() => _lowAttendanceNotif = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text((mutOn(17139) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements'),
                          subtitle: Text((mutOn(17140) ? (!(isArabic)) : (isArabic))
                              ? 'إشعار بالاعلانات الجديدة'
                              : 'Notify about new announcements'),
                          value: _checkInNotif,
                          onChanged: (v) => setState(() => _checkInNotif = v),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: (mutOn(17141) ? (!(isArabic)) : (isArabic)) ? 'حفظ الإعدادات' : 'Save Settings',
              isLoading: _saving,
              onPressed: _save,
            ),
          ),
        ],
      )),
    );
  }
}
