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
    if (!mutOn(17438)) { _currentCtrl.dispose(); }
    if (!mutOn(17439)) { _newCtrl.dispose(); }
    if (!mutOn(17440)) { _confirmCtrl.dispose(); }
    super.dispose();
  }

  bool _isPinShape(String v) =>
      RegExp(r'^\d{4,8}$').hasMatch(v);

  Future<void> _save({required bool isSet, required bool isArabic}) async {
    if (!mutOn(17441)) { setState(() => _error = null); }

    final newPin = PackageNumbers.western(_newCtrl.text);
    final confirmPin = PackageNumbers.western(_confirmCtrl.text);
    final currentPin = PackageNumbers.western(_currentCtrl.text);

    if ((mutOn(17442) ? (_isPinShape(newPin)) : (!_isPinShape(newPin)))) {
      if (!mutOn(17443)) { setState(() => _error = (mutOn(17444) ? (!(isArabic)) : (isArabic))
          ? 'يجب أن يكون PIN بين 4 و 8 أرقام'
          : 'PIN must be 4–8 digits'); }
      return;
    }
    if ((mutOn(17445) ? (newPin == confirmPin) : (newPin != confirmPin))) {
      if (!mutOn(17446)) { setState(() => _error = (mutOn(17447) ? (!(isArabic)) : (isArabic))
          ? 'تأكيد PIN غير مطابق'
          : 'New PIN and confirmation do not match'); }
      return;
    }
    if ((mutOn(17448) ? (isSet || !_isPinShape(currentPin)) : (isSet && (mutOn(17449) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))))) {
      if (!mutOn(17450)) { setState(() => _error = (mutOn(17451) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي'
          : 'Enter the current PIN'); }
      return;
    }

    if (!mutOn(17452)) { setState(() => _saving = (mutOn(17453) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(17454)) { await apiClient.putVoid(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {
          'newPin': newPin,
          if ((mutOn(17455) ? (!(isSet)) : (isSet))) 'currentPin': currentPin,
        },
      ); }
      if ((mutOn(17456) ? (mounted) : (!mounted))) return;
      if (!mutOn(17457)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(17458)) { _currentCtrl.clear(); }
      if (!mutOn(17459)) { _newCtrl.clear(); }
      if (!mutOn(17460)) { _confirmCtrl.clear(); }
      if (!mutOn(17461)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(17462) ? (!(isArabic)) : (isArabic)) ? 'تم حفظ PIN' : 'PIN saved')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(17464) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لتغيير PIN الكيوسك'
              : 'You do not have permission to change the Kiosk PIN')
          : staffErrorText(e, isArabic: isArabic);
      if ((mutOn(17465) ? (!(mounted)) : (mounted))) if (!mutOn(17466)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(17467) ? (!(mounted)) : (mounted))) if (!mutOn(17468)) { setState(() => _saving = (mutOn(17469) ? (true) : (false))); }
    }
  }

  Future<void> _remove({required bool isArabic}) async {
    final currentPin = PackageNumbers.western(_currentCtrl.text);
    if ((mutOn(17470) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))) {
      if (!mutOn(17471)) { setState(() => _error = (mutOn(17472) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي للإزالة'
          : 'Enter the current PIN to remove it'); }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(17473) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
        content: Text((mutOn(17474) ? (!(isArabic)) : (isArabic))
            ? 'سيتم الخروج من وضع الكيوسك بدون PIN. هل أنت متأكد؟'
            : 'Kiosk mode will exit without a PIN. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(17475) ? (true) : (false))),
            child: Text((mutOn(17476) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(17477) ? (false) : (true))),
            child: Text(
              (mutOn(17478) ? (!(isArabic)) : (isArabic)) ? 'إزالة' : 'Remove',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(17479) ? (confirmed == true) : (confirmed != (mutOn(17480) ? (false) : (true))))) return;

    if (!mutOn(17481)) { setState(() {
      if (!mutOn(17482)) { _saving = (mutOn(17483) ? (false) : (true)); }
      if (!mutOn(17484)) { _error = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(17485)) { await apiClient.delete(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {'currentPin': currentPin},
      ); }
      if ((mutOn(17486) ? (mounted) : (!mounted))) return;
      if (!mutOn(17487)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(17488)) { _currentCtrl.clear(); }
      if (!mutOn(17489)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(17490) ? (!(isArabic)) : (isArabic)) ? 'تمت إزالة PIN' : 'PIN removed')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(17492) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لإزالة PIN الكيوسك'
              : 'You do not have permission to remove the Kiosk PIN')
          : staffErrorText(e, isArabic: isArabic);
      if ((mutOn(17493) ? (!(mounted)) : (mounted))) if (!mutOn(17494)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(17495) ? (!(mounted)) : (mounted))) if (!mutOn(17496)) { setState(() => _saving = (mutOn(17497) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(17498) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final info = ref.watch(kioskPinInfoProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17499) ? (!(isArabic)) : (isArabic)) ? 'رقم PIN الكيوسك' : 'Kiosk PIN'),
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
                      (mutOn(17500) ? (!(isSet)) : (isSet))
                          ? ((mutOn(17501) ? (!(isArabic)) : (isArabic))
                              ? 'PIN مضبوط. سيطلب عند الخروج من الكيوسك.'
                              : 'PIN is set. It will be required to exit kiosk mode.')
                          : ((mutOn(17502) ? (!(isArabic)) : (isArabic))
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
                      (mutOn(17503) ? (!(isSet)) : (isSet))
                          ? ((mutOn(17504) ? (!(isArabic)) : (isArabic)) ? 'تغيير PIN' : 'Change PIN')
                          : ((mutOn(17505) ? (!(isArabic)) : (isArabic)) ? 'ضبط PIN' : 'Set PIN'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    if ((mutOn(17506) ? (!(isSet)) : (isSet))) ...[
                      _PinField(
                        controller: _currentCtrl,
                        label: (mutOn(17507) ? (!(isArabic)) : (isArabic)) ? 'PIN الحالي' : 'Current PIN',
                      ),
                      const SizedBox(height: 12),
                    ],
                    _PinField(
                      controller: _newCtrl,
                      label: (mutOn(17508) ? (!(isArabic)) : (isArabic)) ? 'PIN جديد' : 'New PIN',
                    ),
                    const SizedBox(height: 12),
                    _PinField(
                      controller: _confirmCtrl,
                      label: (mutOn(17509) ? (!(isArabic)) : (isArabic)) ? 'تأكيد PIN الجديد' : 'Confirm new PIN',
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
                        onPressed: (mutOn(17511) ? (!(_saving)) : (_saving))
                            ? null
                            : () =>
                                _save(isSet: isSet, isArabic: isArabic),
                        child: (mutOn(17512) ? (!(_saving)) : (_saving))
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : Text((mutOn(17513) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
                      ),
                    ),
                  ],
                ),
              ),
              if ((mutOn(17514) ? (!(isSet)) : (isSet))) ...[
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(17515) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        (mutOn(17516) ? (!(isArabic)) : (isArabic))
                            ? 'أدخل PIN الحالي ثم اضغط إزالة.'
                            : 'Enter the current PIN, then tap Remove.',
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: (mutOn(17517) ? (!(_saving)) : (_saving))
                              ? null
                              : () => _remove(isArabic: isArabic),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                          ),
                          child: Text((mutOn(17518) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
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
          message: (mutOn(17519) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading kiosk PIN',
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
