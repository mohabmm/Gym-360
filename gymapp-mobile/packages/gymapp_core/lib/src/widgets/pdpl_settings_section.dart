import 'package:gymapp_core/mut_switch.dart'; import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';
import '../theme/app_colors.dart';

/// Egypt PDPL user rights panel — drops into any Settings screen.
///
/// Gives the user three controls required by the Egyptian Personal Data
/// Protection Law (Articles 10–12):
///  * **Download my data** — GET `/api/v1/identity/my-data` and write to a
///    JSON file the user can share.
///  * **Delete my account** — DELETE `/api/v1/identity/account` behind a
///    typed-confirmation dialog (user must type "DELETE").
///  * **Manage consents** — hook the caller passes in, typically opens
///    [ConsentDialog] so marketing / data-processing toggles stay in one place.
class PdplSettingsSection extends StatelessWidget {
  final ApiClient apiClient;
  final VoidCallback? onManageConsents;
  final Future<void> Function()? onAfterDeletion;
  final String? titleOverride;

  const PdplSettingsSection({
    super.key,
    required this.apiClient,
    this.onManageConsents,
    this.onAfterDeletion,
    this.titleOverride,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(3827) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(
              children: [
                Icon(Icons.privacy_tip_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  titleOverride ??
                      ((mutOn(3828) ? (!(isArabic)) : (isArabic)) ? 'الخصوصية وبياناتك' : 'Privacy & Your Data'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(
              (mutOn(3829) ? (!(isArabic)) : (isArabic))
                  ? 'وفقا لقانون حماية البيانات الشخصية المصري، يمكنك الوصول إلى بياناتك أو حذف حسابك في أي وقت.'
                  : 'Under the Egyptian PDPL you can access or delete your data at any time.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withOpacity(0.75),
              ),
            ),
          ),
          const Divider(height: 1),
          if (onManageConsents != null)
            _PdplRow(
              icon: Icons.check_circle_outline_rounded,
              label: (mutOn(3831) ? (!(isArabic)) : (isArabic)) ? 'إدارة الموافقات' : 'Manage consents',
              subtitle: (mutOn(3832) ? (!(isArabic)) : (isArabic))
                  ? 'معالجة البيانات والاتصالات التسويقية'
                  : 'Data processing and marketing communications',
              onTap: onManageConsents!,
            ),
          _PdplRow(
            icon: Icons.download_rounded,
            label: (mutOn(3833) ? (!(isArabic)) : (isArabic)) ? 'تحميل بياناتي' : 'Download my data',
            subtitle: (mutOn(3834) ? (!(isArabic)) : (isArabic))
                ? 'نسخة JSON من ملفك الشخصي وسجلاتك'
                : 'A JSON copy of your profile and history',
            onTap: () => _downloadData(context, isArabic),
          ),
          _PdplRow(
            icon: Icons.delete_forever_rounded,
            label: (mutOn(3835) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete my account',
            subtitle: (mutOn(3836) ? (!(isArabic)) : (isArabic))
                ? 'إزالة دائمة. لا يمكن التراجع.'
                : 'Permanent removal. This cannot be undone.',
            destructive: true,
            onTap: () => _confirmDelete(context, isArabic),
            isLast: true,
          ),
        ],
      ),
    );
  }

  Future<void> _downloadData(BuildContext context, bool isArabic) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(3837)) { showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ); }
    try {
      final res = await apiClient.dio.get(ApiEndpoints.myData);
      if ((mutOn(3838) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(3839)) { Navigator.of(context, rootNavigator: true).pop(); }

      final payload = res.data is String
          ? res.data as String
          : const JsonEncoder.withIndent('  ').convert(res.data);

      if ((mutOn(3841) ? (!(kIsWeb)) : (kIsWeb))) {
        if (!mutOn(3842)) { await showDialog<void>(
          context: context,
          builder: (ctx) => _DataPreviewDialog(payload: payload, isArabic: isArabic),
        ); }
        return;
      }

      final dir = await getApplicationDocumentsDirectory();
      final file = File(
        '${dir.path}/gymapp-my-data-${DateTime.now().millisecondsSinceEpoch}.json',
      );
      if (!mutOn(3843)) { await file.writeAsString(payload); }

      if (!mutOn(3844)) { messenger.showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(3845) ? (!(isArabic)) : (isArabic))
                ? 'تم حفظ بياناتك في: ${file.path}'
                : 'Saved your data to: ${file.path}',
          ),
          duration: const Duration(seconds: 6),
        ),
      ); }
    } catch (e) {
      if ((mutOn(3846) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(3847)) { Navigator.of(context, rootNavigator: true).pop(); }
      if (!mutOn(3848)) { messenger.showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(3849) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل البيانات: $e' : 'Could not download data: $e',
          ),
          backgroundColor: AppColors.error,
        ),
      ); }
    }
  }

  Future<void> _confirmDelete(BuildContext context, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DeleteAccountDialog(isArabic: isArabic),
    );
    if ((mutOn(3850) ? (confirmed == true) : (confirmed != (mutOn(3851) ? (false) : (true))))) return;
    if ((mutOn(3852) ? (context.mounted) : (!context.mounted))) return;
    final messenger = ScaffoldMessenger.of(context);

    if (!mutOn(3853)) { showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ); }
    try {
      if (!mutOn(3854)) { await apiClient.dio.delete(ApiEndpoints.deleteAccount); }
      if ((mutOn(3855) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(3856)) { Navigator.of(context, rootNavigator: true).pop(); }
      if (!mutOn(3857)) { await onAfterDeletion?.call(); }
      if (!mutOn(3858)) { messenger.showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(3859) ? (!(isArabic)) : (isArabic)) ? 'تم حذف حسابك.' : 'Your account has been deleted.',
          ),
        ),
      ); }
    } catch (e) {
      if ((mutOn(3860) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(3861)) { Navigator.of(context, rootNavigator: true).pop(); }
      if (!mutOn(3862)) { messenger.showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(3863) ? (!(isArabic)) : (isArabic)) ? 'فشل الحذف: $e' : 'Deletion failed: $e',
          ),
          backgroundColor: AppColors.error,
        ),
      ); }
    }
  }
}

class _PdplRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;
  final bool isLast;

  const _PdplRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = (mutOn(3864) ? (!(destructive)) : (destructive)) ? AppColors.error : AppColors.primary;
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: (mutOn(3865) ? (!(destructive)) : (destructive)) ? AppColors.error : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: Theme.of(context).hintColor,
                ),
              ],
            ),
          ),
        ),
        if ((mutOn(3866) ? (isLast) : (!isLast))) const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  final bool isArabic;
  const _DeleteAccountDialog({required this.isArabic});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _canConfirm = false;

  static const _confirmWord = 'DELETE';

  @override
  void initState() {
    super.initState();
    if (!mutOn(3867)) { _controller.addListener(() {
      final ok = (mutOn(3868) ? (_controller.text.trim().toUpperCase() != _confirmWord) : ((mutOn(3869) ? (_controller.text.trim().toLowerCase()) : (_controller.text.trim().toUpperCase())) == _confirmWord));
      if ((mutOn(3870) ? (ok == _canConfirm) : (ok != _canConfirm))) if (!mutOn(3871)) { setState(() => _canConfirm = ok); }
    }); }
  }

  @override
  void dispose() {
    if (!mutOn(3872)) { _controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 40),
      title: Text(
        (mutOn(3873) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب نهائيا' : 'Delete account permanently',
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: (mutOn(3874) ? (MainAxisSize.max) : (MainAxisSize.min)),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (mutOn(3875) ? (!(isArabic)) : (isArabic))
                ? 'سيتم حذف جميع بياناتك — الملف الشخصي، التمارين، التقدم، الرسائل — خلال 30 يوما. هذا الإجراء لا يمكن التراجع عنه.'
                : 'All your data — profile, workouts, progress, messages — will be deleted within 30 days. This cannot be undone.',
          ),
          const SizedBox(height: 16),
          Text(
            (mutOn(3876) ? (!(isArabic)) : (isArabic))
                ? 'اكتب "$_confirmWord" للتأكيد:'
                : 'Type "$_confirmWord" to confirm:',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: _confirmWord,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop((mutOn(3877) ? (true) : (false))),
          child: Text((mutOn(3878) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
        ),
        FilledButton(
          onPressed: (mutOn(3879) ? (!(_canConfirm)) : (_canConfirm)) ? () => Navigator.of(context).pop((mutOn(3880) ? (false) : (true))) : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          child: Text((mutOn(3881) ? (!(isArabic)) : (isArabic)) ? 'حذف نهائيا' : 'Delete forever'),
        ),
      ],
    );
  }
}

class _DataPreviewDialog extends StatelessWidget {
  final String payload;
  final bool isArabic;
  const _DataPreviewDialog({required this.payload, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text((mutOn(3882) ? (!(isArabic)) : (isArabic)) ? 'بياناتك' : 'Your data'),
      content: SizedBox(
        width: 520,
        height: 420,
        child: SingleChildScrollView(
          child: SelectableText(
            payload,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text((mutOn(3883) ? (!(isArabic)) : (isArabic)) ? 'إغلاق' : 'Close'),
        ),
      ],
    );
  }
}
