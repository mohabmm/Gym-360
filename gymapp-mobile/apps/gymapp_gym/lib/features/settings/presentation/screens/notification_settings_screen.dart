import 'package:flutter/material.dart';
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
    _loadPreferences();
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final data = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.notificationPreferences,
        queryParameters: gymId.isNotEmpty ? {'gymId': gymId} : null,
        parser: (data) => data as Map<String, dynamic>,
      );
      if (mounted) {
        final prefs = (data['preferences'] as List<dynamic>?) ?? [];
        bool findPush(String type) {
          final entry = prefs
              .cast<Map<String, dynamic>>()
              .where((e) =>
                  (e['notificationType'] as String?)
                      ?.toLowerCase() ==
                  type.toLowerCase())
              .firstOrNull;
          return entry?['pushEnabled'] as bool? ?? true;
        }
        setState(() {
          _newMemberNotif = findPush(_kTypeGeneral);
          _paymentNotif = findPush(_kTypePayment);
          _lowAttendanceNotif = findPush(_kTypePackageLow);
          _checkInNotif = findPush(_kTypeAnnouncement);
          _quietHours = {
            for (final key in const ['quietHoursStart', 'quietHoursEnd'])
              if (data[key] != null) key: data[key],
          };
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      final userId = ref.read(authProvider).valueOrNull?.user?.id ?? '';
      await apiClient.put<void>(
        ApiEndpoints.notificationPreferences,
        data: {
          'userId': userId,
          if (gymId.isNotEmpty) 'gymId': gymId,
          ..._quietHours,
          'preferences': [
            {'notificationType': _kTypeGeneral, 'pushEnabled': _newMemberNotif, 'inAppEnabled': _newMemberNotif},
            {'notificationType': _kTypePayment, 'pushEnabled': _paymentNotif, 'inAppEnabled': _paymentNotif},
            {'notificationType': _kTypePackageLow, 'pushEnabled': _lowAttendanceNotif, 'inAppEnabled': _lowAttendanceNotif},
            {'notificationType': _kTypeAnnouncement, 'pushEnabled': _checkInNotif, 'inAppEnabled': _checkInNotif},
          ],
        },
        parser: (_) {},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? 'تم حفظ الإعدادات'
                  : 'Settings saved',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = staffErrorText(
          e,
          isArabic: Localizations.localeOf(context).languageCode == 'ar',
        );
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'إعدادات الإشعارات' : 'Notification Settings'),
      ),
      body: TabletBody(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? AppErrorWidget(
              message: isArabic ? 'خطأ في التحميل' : 'Error loading settings',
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
                          title: Text(isArabic ? 'إشعارات عامة' : 'General'),
                          subtitle: Text(isArabic
                              ? 'تحديثات عامة من النظام'
                              : 'General system updates'),
                          value: _newMemberNotif,
                          onChanged: (v) => setState(() => _newMemberNotif = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(isArabic ? 'دفع جديد' : 'New Payment'),
                          subtitle: Text(isArabic
                              ? 'إشعار عند استلام دفع'
                              : 'Notify when a payment is received'),
                          value: _paymentNotif,
                          onChanged: (v) => setState(() => _paymentNotif = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                              isArabic ? 'انخفاض رصيد الباقة' : 'Package Running Low'),
                          subtitle: Text(isArabic
                              ? 'إشعار عند قرب انتهاء جلسات باقة العضو'
                              : "Notify when a member's package is nearly used up"),
                          value: _lowAttendanceNotif,
                          onChanged: (v) => setState(() => _lowAttendanceNotif = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(isArabic ? 'الإعلانات' : 'Announcements'),
                          subtitle: Text(isArabic
                              ? 'إشعار بالإعلانات الجديدة'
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
              text: isArabic ? 'حفظ الإعدادات' : 'Save Settings',
              isLoading: _saving,
              onPressed: _save,
            ),
          ),
        ],
      )),
    );
  }
}
