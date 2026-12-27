import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../../../../core/providers.dart';
import '../providers/settings_provider.dart';

class KioskPinScreen extends ConsumerStatefulWidget {
  const KioskPinScreen({super.key});

  @override
  ConsumerState<KioskPinScreen> createState() => _KioskPinScreenState();
}

class _KioskPinScreenState extends ConsumerState<KioskPinScreen> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    if (!mutOn(17002)) { _currentCtrl.dispose(); }
    if (!mutOn(17003)) { _newCtrl.dispose(); }
    if (!mutOn(17004)) { _confirmCtrl.dispose(); }
    super.dispose();
  }

  bool _isPinShape(String v) =>
      RegExp(r'^\d{4,8}$').hasMatch(v);

  Future<void> _save({required bool isSet, required bool isArabic}) async {
    if (!mutOn(17005)) { setState(() => _error = null); }

    final newPin = PackageNumbers.western(_newCtrl.text);
    final confirmPin = PackageNumbers.western(_confirmCtrl.text);
    final currentPin = PackageNumbers.western(_currentCtrl.text);

    if ((mutOn(17006) ? (_isPinShape(newPin)) : (!_isPinShape(newPin)))) {
      if (!mutOn(17007)) { setState(() => _error = (mutOn(17008) ? (!(isArabic)) : (isArabic))
          ? 'يجب أن يكون PIN بين 4 و 8 أرقام'
          : 'PIN must be 4–8 digits'); }
      return;
    }
    if ((mutOn(17009) ? (newPin == confirmPin) : (newPin != confirmPin))) {
      if (!mutOn(17010)) { setState(() => _error = (mutOn(17011) ? (!(isArabic)) : (isArabic))
          ? 'تأكيد PIN غير مطابق'
          : 'New PIN and confirmation do not match'); }
      return;
    }
    if ((mutOn(17012) ? (isSet || !_isPinShape(currentPin)) : (isSet && (mutOn(17013) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))))) {
      if (!mutOn(17014)) { setState(() => _error = (mutOn(17015) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي'
          : 'Enter the current PIN'); }
      return;
    }

    if (!mutOn(17016)) { setState(() => _saving = (mutOn(17017) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(17018)) { await apiClient.putVoid(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {
          'newPin': newPin,
          if ((mutOn(17019) ? (!(isSet)) : (isSet))) 'currentPin': currentPin,
        },
      ); }
      if ((mutOn(17020) ? (mounted) : (!mounted))) return;
      if (!mutOn(17021)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(17022)) { _currentCtrl.clear(); }
      if (!mutOn(17023)) { _newCtrl.clear(); }
      if (!mutOn(17024)) { _confirmCtrl.clear(); }
      if (!mutOn(17025)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(17026) ? (!(isArabic)) : (isArabic)) ? 'تم حفظ PIN' : 'PIN saved')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(17028) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لتغيير PIN الكيوسك'
              : 'You do not have permission to change the Kiosk PIN')
          : staffErrorText(e, isArabic: isArabic);
      if ((mutOn(17029) ? (!(mounted)) : (mounted))) if (!mutOn(17030)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(17031) ? (!(mounted)) : (mounted))) if (!mutOn(17032)) { setState(() => _saving = (mutOn(17033) ? (true) : (false))); }
    }
  }

  Future<void> _remove({required bool isArabic}) async {
    final currentPin = PackageNumbers.western(_currentCtrl.text);
    if ((mutOn(17034) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))) {
      if (!mutOn(17035)) { setState(() => _error = (mutOn(17036) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي للإزالة'
          : 'Enter the current PIN to remove it'); }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(17037) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
        content: Text((mutOn(17038) ? (!(isArabic)) : (isArabic))
            ? 'سيتم الخروج من وضع الكيوسك بدون PIN. هل أنت متأكد؟'
            : 'Kiosk mode will exit without a PIN. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(17039) ? (true) : (false))),
            child: Text((mutOn(17040) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(17041) ? (false) : (true))),
            child: Text(
              (mutOn(17042) ? (!(isArabic)) : (isArabic)) ? 'إزالة' : 'Remove',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(17043) ? (confirmed == true) : (confirmed != (mutOn(17044) ? (false) : (true))))) return;

    if (!mutOn(17045)) { setState(() {
      if (!mutOn(17046)) { _saving = (mutOn(17047) ? (false) : (true)); }
      if (!mutOn(17048)) { _error = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(17049)) { await apiClient.delete(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {'currentPin': currentPin},
      ); }
      if ((mutOn(17050) ? (mounted) : (!mounted))) return;
      if (!mutOn(17051)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(17052)) { _currentCtrl.clear(); }
      if (!mutOn(17053)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(17054) ? (!(isArabic)) : (isArabic)) ? 'تمت إزالة PIN' : 'PIN removed')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(17056) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لإزالة PIN الكيوسك'
              : 'You do not have permission to remove the Kiosk PIN')
          : staffErrorText(e, isArabic: isArabic);
      if ((mutOn(17057) ? (!(mounted)) : (mounted))) if (!mutOn(17058)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(17059) ? (!(mounted)) : (mounted))) if (!mutOn(17060)) { setState(() => _saving = (mutOn(17061) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(17062) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final info = ref.watch(kioskPinInfoProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17063) ? (!(isArabic)) : (isArabic)) ? 'رقم PIN الكيوسك' : 'Kiosk PIN'),
      ),
      body: TabletBody(child: info.when(
        data: (i) {
          final isSet = i.isSet;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(17064) ? (!(isSet)) : (isSet))
                          ? ((mutOn(17065) ? (!(isArabic)) : (isArabic))
                              ? 'PIN مضبوط. سيطلب عند الخروج من الكيوسك.'
                              : 'PIN is set. It will be required to exit kiosk mode.')
                          : ((mutOn(17066) ? (!(isArabic)) : (isArabic))
                              ? 'لا يوجد PIN. سيتم الخروج من الكيوسك بدون سؤال. نوصي بضبط PIN لحماية الجهاز.'
                              : 'No PIN is set. Kiosk mode will exit without prompting. Set a PIN to protect the device.'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (mutOn(17067) ? (!(isSet)) : (isSet))
                          ? ((mutOn(17068) ? (!(isArabic)) : (isArabic)) ? 'تغيير PIN' : 'Change PIN')
                          : ((mutOn(17069) ? (!(isArabic)) : (isArabic)) ? 'ضبط PIN' : 'Set PIN'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    if ((mutOn(17070) ? (!(isSet)) : (isSet))) ...[
                      _PinField(
                        controller: _currentCtrl,
                        label: (mutOn(17071) ? (!(isArabic)) : (isArabic)) ? 'PIN الحالي' : 'Current PIN',
                      ),
                      const SizedBox(height: 12),
                    ],
                    _PinField(
                      controller: _newCtrl,
                      label: (mutOn(17072) ? (!(isArabic)) : (isArabic)) ? 'PIN جديد' : 'New PIN',
                    ),
                    const SizedBox(height: 12),
                    _PinField(
                      controller: _confirmCtrl,
                      label: (mutOn(17073) ? (!(isArabic)) : (isArabic)) ? 'تأكيد PIN الجديد' : 'Confirm new PIN',
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: (mutOn(17075) ? (!(_saving)) : (_saving))
                            ? null
                            : () =>
                                _save(isSet: isSet, isArabic: isArabic),
                        child: (mutOn(17076) ? (!(_saving)) : (_saving))
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : Text((mutOn(17077) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
                      ),
                    ),
                  ],
                ),
              ),
              if ((mutOn(17078) ? (!(isSet)) : (isSet))) ...[
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(17079) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        (mutOn(17080) ? (!(isArabic)) : (isArabic))
                            ? 'أدخل PIN الحالي ثم اضغط إزالة.'
                            : 'Enter the current PIN, then tap Remove.',
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: (mutOn(17081) ? (!(_saving)) : (_saving))
                              ? null
                              : () => _remove(isArabic: isArabic),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                          ),
                          child: Text((mutOn(17082) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(17083) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading kiosk PIN',
          onRetry: () => ref.invalidate(kioskPinInfoProvider),
        ),
      )),
    );
  }
}

class _PinField extends StatelessWidget {
  final TextEditingController controller;
  final String label;

  const _PinField({required this.controller, required this.label});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        // Western or Arabic-Indic digits: digitsOnly dropped ٤٣٢١ as it was typed, so an
        // Arabic keyboard could not set a PIN at all.
        FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')),
        LengthLimitingTextInputFormatter(8),
      ],
      decoration: InputDecoration(
        labelText: label,
        hintText: '••••',
        border: const OutlineInputBorder(),
      ),
    );
  }
}
