import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';

/// Shown on the login screen whenever a login saved on the device did not open the app,
/// so the desk knows why the password is asked for again:
///  * the saved login is still being checked,
///  * it is still there but the server could not be reached ("try again"),
///  * the server ended it, it belongs to a non-staff account, or the browser can't read it.
/// A desk that simply signed out sees only the form.
class SavedLoginNotice extends ConsumerWidget {
  const SavedLoginNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final isArabic = (mutOn(15230) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    if ((mutOn(15231) ? (!(auth.isLoading)) : (auth.isLoading))) return _Checking(isArabic: isArabic);

    final failure = auth.valueOrNull?.restoreFailure;
    if (failure != null) {
      return _NoticeBox(
        title: (mutOn(15233) ? (!(isArabic)) : (isArabic)) ? 'حسابك لسه محفوظ على الجهاز' : 'Your login is still saved',
        body: (mutOn(15234) ? (!(isArabic)) : (isArabic))
            ? 'مقدرناش نوصل للسيرفر دلوقتي. ${staffErrorText(failure, isArabic: true)}'
            : 'We could not reach the server just now. ${staffErrorText(failure, isArabic: false)}',
        onRetry: () => ref.invalidate(authProvider),
        isArabic: isArabic,
      );
    }
    if ((mutOn(15235) ? (!(auth.hasError)) : (auth.hasError))) {
      return _NoticeBox(
        title: (mutOn(15236) ? (!(isArabic)) : (isArabic)) ? 'مقدرناش نفتح الدخول المحفوظ' : 'The saved login could not be opened',
        body: (mutOn(15237) ? (!(isArabic)) : (isArabic)) ? 'حاول تاني، أو ادخل من جديد.' : 'Try again, or sign in again.',
        onRetry: () => ref.invalidate(authProvider),
        isArabic: isArabic,
      );
    }

    final dropped = auth.valueOrNull?.dropped;
    if (dropped == null) return const SizedBox.shrink();
    return _NoticeBox(
      title: (mutOn(15239) ? (!(isArabic)) : (isArabic)) ? 'محتاجين تدخل تاني' : 'Please sign in again',
      body: droppedLoginText(dropped.why, isArabic: isArabic),
      detail: dropped.detail,
      isArabic: isArabic,
    );
  }
}

/// One plain sentence for each reason a saved login was dropped.
String droppedLoginText(SavedLoginDrop dropped, {required bool isArabic}) => switch (dropped) {
      SavedLoginDrop.refusedByServer => (mutOn(15240) ? (!(isArabic)) : (isArabic))
          ? 'الدخول المحفوظ انتهى أو اتلغى من السيرفر.'
          : 'The saved login has expired or was ended by the server.',
      SavedLoginDrop.notStaffAccount => (mutOn(15241) ? (!(isArabic)) : (isArabic))
          ? 'الدخول المحفوظ على الجهاز مش لحساب موظف. ادخل بحساب الريسبشن أو المدير.'
          : 'The login saved on this device is not a staff account. Sign in as reception or manager.',
      SavedLoginDrop.unreadable => (mutOn(15242) ? (!(isArabic)) : (isArabic))
          ? 'المتصفح مش قادر يقرأ الدخول المحفوظ.'
          : 'The browser can no longer read the saved login.',
    };

class _Checking extends StatelessWidget {
  const _Checking({required this.isArabic});
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // A still icon, not a spinner: this line stays for as long as the check runs.
          Icon(Icons.hourglass_top, size: 16, color: Theme.of(context).hintColor),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              (mutOn(15243) ? (!(isArabic)) : (isArabic)) ? 'بنراجع الدخول المحفوظ…' : 'Checking the saved login…',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({required this.title, required this.body, required this.isArabic, this.onRetry, this.detail});

  final String title;
  final String body;
  final bool isArabic;
  final VoidCallback? onRetry;

  /// A short technical line for support, always left-to-right.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final retry = onRetry;
    final support = detail;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(body, style: theme.textTheme.bodySmall),
          if (support != null) ...[
            const SizedBox(height: 6),
            Text(
              support,
              key: const ValueKey('dropped-login-detail'),
              textDirection: TextDirection.ltr,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
            ),
          ],
          if (retry != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: retry,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text((mutOn(15246) ? (!(isArabic)) : (isArabic)) ? 'حاول تاني' : 'Try again'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
