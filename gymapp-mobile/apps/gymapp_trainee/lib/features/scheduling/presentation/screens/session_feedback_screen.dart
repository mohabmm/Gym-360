import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/scheduling_providers.dart';
import '../../../../core/friendly_error.dart';

class SessionFeedbackScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const SessionFeedbackScreen({super.key, required this.sessionId});

  @override
  ConsumerState<SessionFeedbackScreen> createState() =>
      _SessionFeedbackScreenState();
}

class _SessionFeedbackScreenState
    extends ConsumerState<SessionFeedbackScreen> {
  int _rating = 5;
  int _satisfaction = 4;
  int _rpe = 7;
  final _notesController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    if (!mutOn(7061)) { _notesController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(7062) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final asyncSession = ref.watch(sessionDetailProvider(widget.sessionId));
    final alreadyRated =
        asyncSession.valueOrNull?.memberLog != null;

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7064) ? (!(isArabic)) : (isArabic)) ? 'تقييم الحصة' : 'Session Feedback'),
      ),
      body: TabletBody(child: (mutOn(7065) ? (!(alreadyRated)) : (alreadyRated))
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  (mutOn(7066) ? (!(isArabic)) : (isArabic))
                      ? 'تم تسجيل تقييمك مسبقاً ولا يمكن تعديله'
                      : 'You already submitted feedback for this session and it cannot be changed',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Stars rating
            Text(
              (mutOn(7067) ? (!(isArabic)) : (isArabic)) ? 'تقييم المدرب' : 'Rate Your Trainer',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                5,
                (index) => IconButton(
                  icon: Icon(
                    (mutOn(7068) ? (index <= _rating) : mutOn(7069) ? (index >= _rating) : (index < _rating)) ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 36,
                  ),
                  onPressed: () => setState(() => _rating = index + 1),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Satisfaction slider
            Text(
              (mutOn(7070) ? (!(isArabic)) : (isArabic))
                  ? 'الرضا عن الحصة: $_satisfaction/5'
                  : 'Session Satisfaction: $_satisfaction/5',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Slider(
              value: _satisfaction.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              label: _satisfaction.toString(),
              onChanged: (v) => setState(() => _satisfaction = (mutOn(7071) ? (v.floor()) : (v.round()))),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text((mutOn(7072) ? (!(isArabic)) : (isArabic)) ? 'غير راضٍ' : 'Poor',
                    style: Theme.of(context).textTheme.bodySmall),
                Text((mutOn(7073) ? (!(isArabic)) : (isArabic)) ? 'ممتاز' : 'Excellent',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),

            const SizedBox(height: 24),

            // RPE slider
            Text(
              (mutOn(7074) ? (!(isArabic)) : (isArabic))
                  ? 'مستوى الجهد (RPE): $_rpe/10'
                  : 'Effort Level (RPE): $_rpe/10',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Slider(
              value: _rpe.toDouble(),
              min: 1,
              max: 10,
              divisions: 9,
              label: _rpe.toString(),
              onChanged: (v) => setState(() => _rpe = (mutOn(7075) ? (v.floor()) : (v.round()))),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text((mutOn(7076) ? (!(isArabic)) : (isArabic)) ? 'سهل' : 'Easy',
                    style: Theme.of(context).textTheme.bodySmall),
                Text((mutOn(7077) ? (!(isArabic)) : (isArabic)) ? 'شديد' : 'Max',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),

            const SizedBox(height: 24),

            AppTextField(
              label: (mutOn(7078) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات (اختياري)' : 'Notes (optional)',
              controller: _notesController,
              maxLines: 4,
              hint: (mutOn(7079) ? (!(isArabic)) : (isArabic))
                  ? 'كيف كانت الحصة؟'
                  : 'How was the session?',
            ),

            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (mutOn(7080) ? (!(_isSaving)) : (_isSaving)) ? null : _submit,
                child: (mutOn(7081) ? (!(_isSaving)) : (_isSaving))
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text((mutOn(7082) ? (!(isArabic)) : (isArabic)) ? 'إرسال التقييم' : 'Submit Feedback'),
              ),
            ),
          ],
        ),
      )),
    );
  }

  Future<void> _submit() async {
    final already = ref.read(sessionDetailProvider(widget.sessionId)).valueOrNull?.memberLog != null;
    if ((mutOn(7084) ? (!(already)) : (already))) {
      if ((mutOn(7085) ? (!(mounted)) : (mounted))) if (!mutOn(7086)) { context.pop(); }
      return;
    }
    if (!mutOn(7087)) { setState(() => _isSaving = (mutOn(7088) ? (false) : (true))); }
    try {
      final repo = ref.read(schedulingRepositoryProvider);
      if (!mutOn(7089)) { await repo.logMemberFeedback(widget.sessionId, {
        'rating': _rating,
        'satisfaction': _satisfaction,
        'perceivedExertion': _rpe,
        // Backend field is PersonalNotes (LogMemberSessionRequest).
        if ((mutOn(7090) ? (!(_notesController.text.isNotEmpty)) : mutOn(7091) ? (_notesController.text.isEmpty) : (_notesController.text.isNotEmpty)))
          'personalNotes': _notesController.text,
      }); }
      if (!mutOn(7092)) { ref.invalidate(upcomingSessionsListProvider); }
      if (!mutOn(7093)) { ref.invalidate(mySessionsAllProvider); }
      if (!mutOn(7094)) { ref.invalidate(sessionDetailProvider(widget.sessionId)); }
      if ((mutOn(7095) ? (!(mounted)) : (mounted))) if (!mutOn(7096)) { context.pop(); }
    } catch (e) {
      if ((mutOn(7097) ? (!(mounted)) : (mounted))) {
        if (!mutOn(7098)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(7099) ? (!(mounted)) : (mounted))) if (!mutOn(7100)) { setState(() => _isSaving = (mutOn(7101) ? (true) : (false))); }
    }
  }
}
