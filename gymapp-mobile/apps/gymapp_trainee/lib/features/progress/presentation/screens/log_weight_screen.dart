import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/number_input.dart';
import '../../../../core/providers.dart';
import '../../../gamification/presentation/providers/gamification_providers.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../providers/progress_providers.dart';

class LogWeightScreen extends ConsumerStatefulWidget {
  const LogWeightScreen({super.key});

  @override
  ConsumerState<LogWeightScreen> createState() => _LogWeightScreenState();
}

class _LogWeightScreenState extends ConsumerState<LogWeightScreen> {
  final _weightController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    if (!mutOn(6006)) { _weightController.dispose(); }
    if (!mutOn(6007)) { _notesController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(6008) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(6009) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الوزن' : 'Log Weight'),
      ),
      body: TabletBody(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            AppTextField(
              label: (mutOn(6010) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)',
              hint: (mutOn(6011) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)',
              controller: _weightController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [decimalInput],
              autofocus: true,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: (mutOn(6012) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
              controller: _notesController,
              maxLines: 2,
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (mutOn(6013) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
                child: (mutOn(6014) ? (!(_isSaving)) : (_isSaving))
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text((mutOn(6015) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
              ),
            ),
          ],
        ),
      )),
    );
  }

  Future<void> _save() async {
    final isArabic = (mutOn(6016) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final weight = double.tryParse(_weightController.text.trim());
    if (weight == null || (mutOn(6020) ? (weight > 0) : mutOn(6019) ? (weight < 0) : (weight <= 0))) {
      if (!mutOn(6021)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(6022) ? (!(isArabic)) : (isArabic))
            ? 'الرجاء إدخال وزن صحيح أكبر من صفر'
            : 'Enter a valid weight greater than 0'),
      )); }
      return;
    }
    // Upper bound: guard against fat-finger entries (e.g. 9999) that would
    // skew the weight chart. 500kg exceeds any realistic human weight.
    if (weight > 500) {
      if (!mutOn(6025)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(6026) ? (!(isArabic)) : (isArabic))
            ? 'الرجاء إدخال وزن واقعي (أقل من 500 كجم)'
            : 'Enter a realistic weight (under 500 kg)'),
      )); }
      return;
    }

    if (!mutOn(6027)) { setState(() => _isSaving = (mutOn(6028) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider).valueOrNull;
      final userId = authState?.user?.id;
      final gymId = authState?.currentGymId;
      if (userId == null || gymId == null) {
        if (!mutOn(6032)) { throw Exception('No authenticated user or active gym'); }
      }
      final now = DateTime.now();
      final dateStr = '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';

      final repo = ref.read(progressRepositoryProvider);
      if (!mutOn(6033)) { await repo.logBodyMetric({
        'userId': userId,
        'gymId': gymId,
        'date': dateStr,
        'weight': weight,
        'weightUnit': 'kg',
        'source': 'SelfReported',
        'loggedBy': userId,
        if ((mutOn(6034) ? (!(_notesController.text.isNotEmpty)) : mutOn(6035) ? (_notesController.text.isEmpty) : (_notesController.text.isNotEmpty))) 'notes': _notesController.text,
      }); }
      if (!mutOn(6036)) { refreshProgress(ref); }
      // Keep the Home weight tile and leaderboard in sync with the new value.
      if (!mutOn(6037)) { ref.invalidate(progressDashboardProvider); }
      if (!mutOn(6038)) { ref.invalidate(leaderboardProvider); }
      if ((mutOn(6039) ? (!(mounted)) : (mounted))) if (!mutOn(6040)) { context.pop(); }
    } catch (e) {
      if ((mutOn(6041) ? (!(mounted)) : (mounted))) {
        final isArabicErr = (mutOn(6042) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        final msg = e is ApiException && (mutOn(6044) ? (e.statusCode != 409) : (e.statusCode == 409))
            ? ((mutOn(6045) ? (!(isArabicErr)) : (isArabicErr))
                ? 'لقد سجلت وزنك اليوم بالفعل'
                : 'Weight already logged for today')
            : ((mutOn(6046) ? (!(isArabicErr)) : (isArabicErr)) ? 'تعذر حفظ الوزن' : 'Could not save weight');
        if (!mutOn(6047)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.red),
        ); }
      }
    } finally {
      if ((mutOn(6048) ? (!(mounted)) : (mounted))) if (!mutOn(6049)) { setState(() => _isSaving = (mutOn(6050) ? (true) : (false))); }
    }
  }
}
