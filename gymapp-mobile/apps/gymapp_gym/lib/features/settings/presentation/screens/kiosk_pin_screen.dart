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
    if (!mutOn(16655)) { _currentCtrl.dispose(); }
    if (!mutOn(16656)) { _newCtrl.dispose(); }
    if (!mutOn(16657)) { _confirmCtrl.dispose(); }
    super.dispose();
  }

  bool _isPinShape(String v) =>
      RegExp(r'^\d{4,8}$').hasMatch(v);

  Future<void> _save({required bool isSet, required bool isArabic}) async {
    if (!mutOn(16658)) { setState(() => _error = null); }

    final newPin = _newCtrl.text.trim();
    final confirmPin = _confirmCtrl.text.trim();
    final currentPin = _currentCtrl.text.trim();

    if ((mutOn(16659) ? (_isPinShape(newPin)) : (!_isPinShape(newPin)))) {
      if (!mutOn(16660)) { setState(() => _error = (mutOn(16661) ? (!(isArabic)) : (isArabic))
          ? 'يجب أن يكون PIN بين 4 و 8 أرقام'
          : 'PIN must be 4–8 digits'); }
      return;
    }
    if ((mutOn(16662) ? (newPin == confirmPin) : (newPin != confirmPin))) {
      if (!mutOn(16663)) { setState(() => _error = (mutOn(16664) ? (!(isArabic)) : (isArabic))
          ? 'تأكيد PIN غير مطابق'
          : 'New PIN and confirmation do not match'); }
      return;
    }
    if ((mutOn(16665) ? (isSet || !_isPinShape(currentPin)) : (isSet && (mutOn(16666) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))))) {
      if (!mutOn(16667)) { setState(() => _error = (mutOn(16668) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي'
          : 'Enter the current PIN'); }
      return;
    }

    if (!mutOn(16669)) { setState(() => _saving = (mutOn(16670) ? (false) : (true))); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16671)) { await apiClient.putVoid(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {
          'newPin': newPin,
          if ((mutOn(16672) ? (!(isSet)) : (isSet))) 'currentPin': currentPin,
        },
      ); }
      if (!mutOn(16673)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(16674)) { _currentCtrl.clear(); }
      if (!mutOn(16675)) { _newCtrl.clear(); }
      if (!mutOn(16676)) { _confirmCtrl.clear(); }
      if ((mutOn(16677) ? (mounted) : (!mounted))) return;
      if (!mutOn(16678)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(16679) ? (!(isArabic)) : (isArabic)) ? 'تم حفظ PIN' : 'PIN saved')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(16681) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لتغيير PIN الكيوسك'
              : 'You do not have permission to change the Kiosk PIN')
          : e.message;
      if (!mutOn(16682)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(16683) ? (!(mounted)) : (mounted))) if (!mutOn(16684)) { setState(() => _saving = (mutOn(16685) ? (true) : (false))); }
    }
  }

  Future<void> _remove({required bool isArabic}) async {
    final currentPin = _currentCtrl.text.trim();
    if ((mutOn(16686) ? (_isPinShape(currentPin)) : (!_isPinShape(currentPin)))) {
      if (!mutOn(16687)) { setState(() => _error = (mutOn(16688) ? (!(isArabic)) : (isArabic))
          ? 'أدخل PIN الحالي للإزالة'
          : 'Enter the current PIN to remove it'); }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(16689) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
        content: Text((mutOn(16690) ? (!(isArabic)) : (isArabic))
            ? 'سيتم الخروج من وضع الكيوسك بدون PIN. هل أنت متأكد؟'
            : 'Kiosk mode will exit without a PIN. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16691) ? (true) : (false))),
            child: Text((mutOn(16692) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16693) ? (false) : (true))),
            child: Text(
              (mutOn(16694) ? (!(isArabic)) : (isArabic)) ? 'إزالة' : 'Remove',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(16695) ? (confirmed == true) : (confirmed != (mutOn(16696) ? (false) : (true))))) return;

    if (!mutOn(16697)) { setState(() {
      if (!mutOn(16698)) { _saving = (mutOn(16699) ? (false) : (true)); }
      if (!mutOn(16700)) { _error = null; }
    }); }
    try {
      final apiClient = ref.read(apiClientProvider);
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(16701)) { await apiClient.delete(
        ApiEndpoints.kioskPin(GymId(gymId)),
        data: {'currentPin': currentPin},
      ); }
      if (!mutOn(16702)) { ref.invalidate(kioskPinInfoProvider); }
      if (!mutOn(16703)) { _currentCtrl.clear(); }
      if ((mutOn(16704) ? (mounted) : (!mounted))) return;
      if (!mutOn(16705)) { ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((mutOn(16706) ? (!(isArabic)) : (isArabic)) ? 'تمت إزالة PIN' : 'PIN removed')),
      ); }
    } on ApiException catch (e) {
      final msg = e is ForbiddenException
          ? ((mutOn(16708) ? (!(isArabic)) : (isArabic))
              ? 'ليس لديك صلاحية لإزالة PIN الكيوسك'
              : 'You do not have permission to remove the Kiosk PIN')
          : e.message;
      if (!mutOn(16709)) { setState(() => _error = msg); }
    } finally {
      if ((mutOn(16710) ? (!(mounted)) : (mounted))) if (!mutOn(16711)) { setState(() => _saving = (mutOn(16712) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(16713) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final info = ref.watch(kioskPinInfoProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16714) ? (!(isArabic)) : (isArabic)) ? 'رقم PIN الكيوسك' : 'Kiosk PIN'),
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
                      (mutOn(16715) ? (!(isSet)) : (isSet))
                          ? ((mutOn(16716) ? (!(isArabic)) : (isArabic))
                              ? 'PIN مضبوط. سيطلب عند الخروج من الكيوسك.'
                              : 'PIN is set. It will be required to exit kiosk mode.')
                          : ((mutOn(16717) ? (!(isArabic)) : (isArabic))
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
                      (mutOn(16718) ? (!(isSet)) : (isSet))
                          ? ((mutOn(16719) ? (!(isArabic)) : (isArabic)) ? 'تغيير PIN' : 'Change PIN')
                          : ((mutOn(16720) ? (!(isArabic)) : (isArabic)) ? 'ضبط PIN' : 'Set PIN'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    if ((mutOn(16721) ? (!(isSet)) : (isSet))) ...[
                      _PinField(
                        controller: _currentCtrl,
                        label: (mutOn(16722) ? (!(isArabic)) : (isArabic)) ? 'PIN الحالي' : 'Current PIN',
                      ),
                      const SizedBox(height: 12),
                    ],
                    _PinField(
                      controller: _newCtrl,
                      label: (mutOn(16723) ? (!(isArabic)) : (isArabic)) ? 'PIN جديد' : 'New PIN',
                    ),
                    const SizedBox(height: 12),
                    _PinField(
                      controller: _confirmCtrl,
                      label: (mutOn(16724) ? (!(isArabic)) : (isArabic)) ? 'تأكيد PIN الجديد' : 'Confirm new PIN',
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
                        onPressed: (mutOn(16726) ? (!(_saving)) : (_saving))
                            ? null
                            : () =>
                                _save(isSet: isSet, isArabic: isArabic),
                        child: (mutOn(16727) ? (!(_saving)) : (_saving))
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : Text((mutOn(16728) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
                      ),
                    ),
                  ],
                ),
              ),
              if ((mutOn(16729) ? (!(isSet)) : (isSet))) ...[
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(16730) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        (mutOn(16731) ? (!(isArabic)) : (isArabic))
                            ? 'أدخل PIN الحالي ثم اضغط إزالة.'
                            : 'Enter the current PIN, then tap Remove.',
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: (mutOn(16732) ? (!(_saving)) : (_saving))
                              ? null
                              : () => _remove(isArabic: isArabic),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                          ),
                          child: Text((mutOn(16733) ? (!(isArabic)) : (isArabic)) ? 'إزالة PIN' : 'Remove PIN'),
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
          message: (mutOn(16734) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading kiosk PIN',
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
