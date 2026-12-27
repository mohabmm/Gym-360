import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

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
    if (!mutOn(16744)) { _currentCtrl.dispose(); }
    if (!mutOn(16745)) { _newCtrl.dispose(); }
    if (!mutOn(16746)) { _confirmCtrl.dispose(); }
    super.dispose();
  }

  bool _isPinShape(String v) =>
      RegExp(r'^\d{4,8}$').hasMatch(v);

  Future<void> _save({required bool isSet, required bool isArabic}) async {
    if (!mutOn(16747)) { setState(() => _error = null); }

    final newPin = _newCtrl.text.trim();
    final confirmPin = _confirmCtrl.text.trim();
    final currentPin = _currentCtrl.text.trim();

    if ((mutOn(16748) ? (_isPinShape(newPin)) : (!_isPinShape(newPin)))) {
      if (!mutOn(16749)) { setState(() => _error = (mutOn(16750) ? (!(isArabic)) : (isArabic))
          ? 'يجب أن يكون PIN بين 4 و 8 أرقام'
          : 'PIN must be 4–8 digits'); }
      return;
    }
    if ((mutOn(16751) ? (newPin == confirmPin) : (newPin != confirmPin))) {
      if (!mutOn(16752)) { setState(() => _error = (mutOn(16753) ? (!(isArabic)) : (isArabic))
          ? 'تأكيد PIN غير مطابق'
          : 'New PIN and confirmation do not match'); }
      return;
    }
    if ((mutOn(16754) ? (isSet || !_isPinShape(currentPin)) : (isSet && (mutOn(16755) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))))) {
      if (!mutOn(16756)) { setState(() => _error = (mutOn(16757) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي'
          : 'Enter the current PIN'); }
      return;
    }

    if (!mutOn(16758)) { setState(() => _saving = (mutOn(16759) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16760)) { await apiClient.putVoid(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {
          'newPin': newPin,
          if ((mutOn(16761) ? (!(isSet)) : (isSet))) 'currentPin': currentPin,
        },
      ); }
      if (!mutOn(16762)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(16763)) { _currentCtrl.clear(); }
      if (!mutOn(16764)) { _newCtrl.clear(); }
      if (!mutOn(16765)) { _confirmCtrl.clear(); }
      if ((mutOn(16766) ? (mounted) : (!mounted))) return;
      if (!mutOn(16767)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(16768) ? (!(isArabic)) : (isArabic)) ? 'تم حفظ PIN' : 'PIN saved')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(16770) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لتغيير PIN الكيوسك'
              : 'You do not have permission to change the Kiosk PIN')
          : e.message;
      if (!mutOn(16771)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(16772) ? (!(mounted)) : (mounted))) if (!mutOn(16773)) { setState(() => _saving = (mutOn(16774) ? (true) : (false))); }
    }
  }

  Future<void> _remove({required bool isArabic}) async {
    final currentPin = _currentCtrl.text.trim();
    if ((mutOn(16775) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))) {
      if (!mutOn(16776)) { setState(() => _error = (mutOn(16777) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي للإزالة'
          : 'Enter the current PIN to remove it'); }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16778) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
        content: Text((mutOn(16779) ? (!(isArabic)) : (isArabic))
            ? 'سيتم الخروج من وضع الكيوسك بدون PIN. هل أنت متأكد؟'
            : 'Kiosk mode will exit without a PIN. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16780) ? (true) : (false))),
            child: Text((mutOn(16781) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16782) ? (false) : (true))),
            child: Text(
              (mutOn(16783) ? (!(isArabic)) : (isArabic)) ? 'إزالة' : 'Remove',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(16784) ? (confirmed == true) : (confirmed != (mutOn(16785) ? (false) : (true))))) return;

    if (!mutOn(16786)) { setState(() {
      if (!mutOn(16787)) { _saving = (mutOn(16788) ? (false) : (true)); }
      if (!mutOn(16789)) { _error = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16790)) { await apiClient.delete(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {'currentPin': currentPin},
      ); }
      if (!mutOn(16791)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(16792)) { _currentCtrl.clear(); }
      if ((mutOn(16793) ? (mounted) : (!mounted))) return;
      if (!mutOn(16794)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(16795) ? (!(isArabic)) : (isArabic)) ? 'تمت إزالة PIN' : 'PIN removed')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(16797) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لإزالة PIN الكيوسك'
              : 'You do not have permission to remove the Kiosk PIN')
          : e.message;
      if (!mutOn(16798)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(16799) ? (!(mounted)) : (mounted))) if (!mutOn(16800)) { setState(() => _saving = (mutOn(16801) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16802) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final info = ref.watch(kioskPinInfoProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16803) ? (!(isArabic)) : (isArabic)) ? 'رقم PIN الكيوسك' : 'Kiosk PIN'),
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
                      (mutOn(16804) ? (!(isSet)) : (isSet))
                          ? ((mutOn(16805) ? (!(isArabic)) : (isArabic))
                              ? 'PIN مضبوط. سيطلب عند الخروج من الكيوسك.'
                              : 'PIN is set. It will be required to exit kiosk mode.')
                          : ((mutOn(16806) ? (!(isArabic)) : (isArabic))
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
                      (mutOn(16807) ? (!(isSet)) : (isSet))
                          ? ((mutOn(16808) ? (!(isArabic)) : (isArabic)) ? 'تغيير PIN' : 'Change PIN')
                          : ((mutOn(16809) ? (!(isArabic)) : (isArabic)) ? 'ضبط PIN' : 'Set PIN'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    if ((mutOn(16810) ? (!(isSet)) : (isSet))) ...[
                      _PinField(
                        controller: _currentCtrl,
                        label: (mutOn(16811) ? (!(isArabic)) : (isArabic)) ? 'PIN الحالي' : 'Current PIN',
                      ),
                      const SizedBox(height: 12),
                    ],
                    _PinField(
                      controller: _newCtrl,
                      label: (mutOn(16812) ? (!(isArabic)) : (isArabic)) ? 'PIN جديد' : 'New PIN',
                    ),
                    const SizedBox(height: 12),
                    _PinField(
                      controller: _confirmCtrl,
                      label: (mutOn(16813) ? (!(isArabic)) : (isArabic)) ? 'تأكيد PIN الجديد' : 'Confirm new PIN',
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
                        onPressed: (mutOn(16815) ? (!(_saving)) : (_saving))
                            ? null
                            : () =>
                                _save(isSet: isSet, isArabic: isArabic),
                        child: (mutOn(16816) ? (!(_saving)) : (_saving))
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : Text((mutOn(16817) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
                      ),
                    ),
                  ],
                ),
              ),
              if ((mutOn(16818) ? (!(isSet)) : (isSet))) ...[
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(16819) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        (mutOn(16820) ? (!(isArabic)) : (isArabic))
                            ? 'أدخل PIN الحالي ثم اضغط إزالة.'
                            : 'Enter the current PIN, then tap Remove.',
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: (mutOn(16821) ? (!(_saving)) : (_saving))
                              ? null
                              : () => _remove(isArabic: isArabic),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                          ),
                          child: Text((mutOn(16822) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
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
          message: (mutOn(16823) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading kiosk PIN',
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
        FilteringTextInputFormatter.digitsOnly,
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
