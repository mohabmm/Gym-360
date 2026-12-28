import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';
import '../network/connection_error_text.dart';
import '../services/share_file.dart';
import '../theme/app_colors.dart';

/// Egypt PDPL user rights panel — drops into any Settings screen.
///
/// Gives the user the two controls required by the Egyptian Personal Data
/// Protection Law (Articles 10–12):
///  * **Download my data** — GET `/api/v1/identity/my-data` and hand it to
///    the share sheet as a JSON file, to save or send.
///  * **Delete my account** — DELETE `/api/v1/identity/account` behind a
///    typed-confirmation dialog (user must type the word it shows).
class PdplSettingsSection extends StatelessWidget {
  final ApiClient apiClient;
  final Future<void> Function()? onAfterDeletion;

  const PdplSettingsSection({
    super.key,
    required this.apiClient,
    this.onAfterDeletion,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(3671) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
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
                  (mutOn(3672) ? (!(isArabic)) : (isArabic)) ? 'الخصوصية وبياناتك' : 'Privacy & Your Data',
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
              (mutOn(3673) ? (!(isArabic)) : (isArabic))
                  ? 'وفقا لقانون حماية البيانات الشخصية المصري، يمكنك الوصول إلى بياناتك أو حذف حسابك في أي وقت.'
                  : 'Under the Egyptian PDPL you can access or delete your data at any time.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withOpacity(0.75),
              ),
            ),
          ),
          const Divider(height: 1),
          _PdplRow(
            icon: Icons.download_rounded,
            label: (mutOn(3674) ? (!(isArabic)) : (isArabic)) ? 'تحميل بياناتي' : 'Download my data',
            subtitle: (mutOn(3675) ? (!(isArabic)) : (isArabic))
                ? 'نسخة JSON من ملفك الشخصي وسجلاتك'
                : 'A JSON copy of your profile and history',
            onTap: () => _downloadData(context, isArabic),
          ),
          _PdplRow(
            icon: Icons.delete_forever_rounded,
            label: (mutOn(3676) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب' : 'Delete my account',
            subtitle: (mutOn(3677) ? (!(isArabic)) : (isArabic))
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
    if (!mutOn(3678)) { showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ); }
    try {
      final export = await apiClient
          .get<Map<String, dynamic>>(
            ApiEndpoints.myData,
            parser: (data) => Map<String, dynamic>.from(data as Map),
          )
          .whenComplete(() {
        if ((mutOn(3679) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(3680)) { Navigator.of(context, rootNavigator: true).pop(); }
      });
      if ((mutOn(3681) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(3682)) { await SharedFile.myData(export).share(context); }
    } catch (_) {
      if (!mutOn(3683)) { messenger.showSnackBar(
        SnackBar(
          content: Text(
            (mutOn(3684) ? (!(isArabic)) : (isArabic))
                ? 'ماقدرناش نجهّز بياناتك دلوقتي. جرّب تاني بعد شوية.'
                : "We couldn't prepare your data right now. Please try again in a bit.",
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
    if ((mutOn(3685) ? (confirmed == true) : (confirmed != (mutOn(3686) ? (false) : (true))))) return;
    if ((mutOn(3687) ? (context.mounted) : (!context.mounted))) return;
    final messenger = ScaffoldMessenger.of(context);

    if (!mutOn(3688)) { showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ); }
    try {
      if (!mutOn(3689)) { await apiClient.delete(ApiEndpoints.deleteAccount); }
    } catch (e) {
      if ((mutOn(3690) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(3691)) { Navigator.of(context, rootNavigator: true).pop(); }
      if (!mutOn(3692)) { messenger.showSnackBar(
        SnackBar(
          content: Text(ConnectionErrorText.of(e, isArabic: isArabic) ??
              ((mutOn(3693) ? (!(isArabic)) : (isArabic))
                  ? 'حسابك ماتحذفش. جرّب تاني بعد شوية.'
                  : "Your account wasn't deleted. Please try again in a bit.")),
          backgroundColor: AppColors.error,
        ),
      ); }
      return;
    }
    if ((mutOn(3694) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(3695)) { Navigator.of(context, rootNavigator: true).pop(); }
    if (!mutOn(3696)) { messenger.showSnackBar(
      SnackBar(
        content: Text(
          (mutOn(3697) ? (!(isArabic)) : (isArabic)) ? 'تم حذف حسابك.' : 'Your account has been deleted.',
        ),
      ),
    ); }
    if (!mutOn(3698)) { await onAfterDeletion?.call(); }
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
    final color = (mutOn(3699) ? (!(destructive)) : (destructive)) ? AppColors.error : AppColors.primary;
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
                          color: (mutOn(3700) ? (!(destructive)) : (destructive)) ? AppColors.error : null,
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
        if ((mutOn(3701) ? (isLast) : (!isLast))) const Divider(height: 1, indent: 16, endIndent: 16),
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

  /// An Arabic keyboard has no Latin letters, so the Arabic page asks for an Arabic word.
  String get _confirmWord => (mutOn(3702) ? (!(widget.isArabic)) : (widget.isArabic)) ? 'حذف' : 'DELETE';

  @override
  void initState() {
    super.initState();
    if (!mutOn(3703)) { _controller.addListener(() {
      final ok = (mutOn(3704) ? (_controller.text.trim().toUpperCase() != _confirmWord) : ((mutOn(3705) ? (_controller.text.trim().toLowerCase()) : (_controller.text.trim().toUpperCase())) == _confirmWord));
      if ((mutOn(3706) ? (ok == _canConfirm) : (ok != _canConfirm))) if (!mutOn(3707)) { setState(() => _canConfirm = ok); }
    }); }
  }

  @override
  void dispose() {
    if (!mutOn(3708)) { _controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 40),
      title: Text(
        (mutOn(3709) ? (!(isArabic)) : (isArabic)) ? 'حذف الحساب نهائيا' : 'Delete account permanently',
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: (mutOn(3710) ? (MainAxisSize.max) : (MainAxisSize.min)),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (mutOn(3711) ? (!(isArabic)) : (isArabic))
                ? 'حسابك هيتقفل دلوقتي ومش هينفع ترجعه. لو عايز بياناتك القديمة تتمسح كمان، اطلب ده من فريق جيم 360.'
                : 'Your account closes now and cannot be opened again. To have your old data erased as well, ask the Gym 360 team.',
          ),
          const SizedBox(height: 16),
          Text(
            (mutOn(3712) ? (!(isArabic)) : (isArabic))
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
          onPressed: () => Navigator.of(context).pop((mutOn(3713) ? (true) : (false))),
          child: Text((mutOn(3714) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
        ),
        FilledButton(
          onPressed: (mutOn(3715) ? (!(_canConfirm)) : (_canConfirm)) ? () => Navigator.of(context).pop((mutOn(3716) ? (false) : (true))) : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          child: Text((mutOn(3717) ? (!(isArabic)) : (isArabic)) ? 'حذف نهائيا' : 'Delete forever'),
        ),
      ],
    );
  }
}
