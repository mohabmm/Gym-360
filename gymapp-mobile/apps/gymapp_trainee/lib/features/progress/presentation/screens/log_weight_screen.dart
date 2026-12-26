import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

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
    if (!mutOn(5982)) { _weightController.dispose(); }
    if (!mutOn(5983)) { _notesController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(5984) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(5985) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الوزن' : 'Log Weight'),
      ),
      body: TabletBody(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            AppTextField(
              label: (mutOn(5986) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)',
              hint: (mutOn(5987) ? (!(isArabic)) : (isArabic)) ? 'الوزن (كجم)' : 'Weight (kg)',
              controller: _weightController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              autofocus: true,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: (mutOn(5988) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات' : 'Notes',
              controller: _notesController,
              maxLines: 2,
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (mutOn(5989) ? (!(_isSaving)) : (_isSaving)) ? null : _save,
                child: (mutOn(5990) ? (!(_isSaving)) : (_isSaving))
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text((mutOn(5991) ? (!(isArabic)) : (isArabic)) ? 'حفظ' : 'Save'),
              ),
            ),
          ],
        ),
      )),
    );
  }

  Future<void> _save() async {
    final isArabic = (mutOn(5992) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final weight = double.tryParse(_weightController.text.trim());
    if (weight == null || (mutOn(5996) ? (weight > 0) : mutOn(5995) ? (weight < 0) : (weight <= 0))) {
      if (!mutOn(5997)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(5998) ? (!(isArabic)) : (isArabic))
            ? 'الرجاء إدخال وزن صحيح أكبر من صفر'
            : 'Enter a valid weight greater than 0'),
      )); }
      return;
    }
    // Upper bound: guard against fat-finger entries (e.g. 9999) that would
    // skew the weight chart. 500kg exceeds any realistic human weight.
    if (weight > 500) {
      if (!mutOn(6001)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(6002) ? (!(isArabic)) : (isArabic))
            ? 'الرجاء إدخال وزن واقعي (أقل من 500 كجم)'
            : 'Enter a realistic weight (under 500 kg)'),
      )); }
      return;
    }

    if (!mutOn(6003)) { setState(() => _isSaving = (mutOn(6004) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider).valueOrNull;
      final userId = authState?.user?.id;
      final gymId = authState?.currentGymId;
      if (userId == null || gymId == null) {
        if (!mutOn(6008)) { throw Exception('No authenticated user or active gym'); }
      }
      final now = DateTime.now();
      final dateStr = '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';

      final repo = ref.read(progressRepositoryProvider);
      if (!mutOn(6009)) { await repo.logBodyMetric({
        'userId': userId,
        'gymId': gymId,
        'date': dateStr,
        'weight': weight,
        'weightUnit': 'kg',
        'source': 'SelfReported',
        'loggedBy': userId,
        if ((mutOn(6010) ? (!(_notesController.text.isNotEmpty)) : mutOn(6011) ? (_notesController.text.isEmpty) : (_notesController.text.isNotEmpty))) 'notes': _notesController.text,
      }); }
      if (!mutOn(6012)) { refreshProgress(ref); }
      // Keep the Home weight tile and leaderboard in sync with the new value.
      if (!mutOn(6013)) { ref.invalidate(progressDashboardProvider); }
      if (!mutOn(6014)) { ref.invalidate(leaderboardProvider); }
      if ((mutOn(6015) ? (!(mounted)) : (mounted))) if (!mutOn(6016)) { context.pop(); }
    } catch (e) {
      if ((mutOn(6017) ? (!(mounted)) : (mounted))) {
        final isArabicErr = (mutOn(6018) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        final msg = e is ApiException && (mutOn(6020) ? (e.statusCode != 409) : (e.statusCode == 409))
            ? ((mutOn(6021) ? (!(isArabicErr)) : (isArabicErr))
                ? 'لقد سجلت وزنك اليوم بالفعل'
                : 'Weight already logged for today')
            : ((mutOn(6022) ? (!(isArabicErr)) : (isArabicErr)) ? 'تعذر حفظ الوزن' : 'Could not save weight');
        if (!mutOn(6023)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.red),
        ); }
      }
    } finally {
      if ((mutOn(6024) ? (!(mounted)) : (mounted))) if (!mutOn(6025)) { setState(() => _isSaving = (mutOn(6026) ? (true) : (false))); }
    }
  }
}
