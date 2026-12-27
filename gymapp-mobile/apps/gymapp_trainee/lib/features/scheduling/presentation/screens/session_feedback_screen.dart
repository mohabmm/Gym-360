import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/scheduling_providers.dart';
import '../../../../core/friendly_error.dart';
import '../../../../core/reloads.dart';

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
  /// What the member already tapped after the session, until they move the slider.
  int? _movedRpe;
  int get _rpe => _movedRpe ?? _log?.perceivedExertion ?? 7;
  SessionMemberLogModel? get _log => ref.read(sessionDetailProvider(widget.sessionId)).valueOrNull?.memberLog;
  final _notesController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    if (!mutOn(6866)) { _notesController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(6867) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final asyncSession = ref.watch(sessionDetailProvider(widget.sessionId));
    final alreadyRated =
        asyncSession.valueOrNull?.memberLog?.rating != null;

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(6869) ? (!(isArabic)) : (isArabic)) ? 'تقييم الحصة' : 'Session Feedback'),
      ),
      body: TabletBody(child: (mutOn(6870) ? (!(alreadyRated)) : (alreadyRated))
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  (mutOn(6871) ? (!(isArabic)) : (isArabic))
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
              (mutOn(6872) ? (!(isArabic)) : (isArabic)) ? 'تقييم المدرب' : 'Rate Your Trainer',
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
                    (mutOn(6873) ? (index <= _rating) : mutOn(6874) ? (index >= _rating) : (index < _rating)) ? Icons.star : Icons.star_border,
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
              (mutOn(6875) ? (!(isArabic)) : (isArabic))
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
              onChanged: (v) => setState(() => _satisfaction = (mutOn(6876) ? (v.floor()) : (v.round()))),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text((mutOn(6877) ? (!(isArabic)) : (isArabic)) ? 'غير راضٍ' : 'Poor',
                    style: Theme.of(context).textTheme.bodySmall),
                Text((mutOn(6878) ? (!(isArabic)) : (isArabic)) ? 'ممتاز' : 'Excellent',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),

            const SizedBox(height: 24),

            // RPE slider
            Text(
              (mutOn(6879) ? (!(isArabic)) : (isArabic))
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
              onChanged: (v) => setState(() => _movedRpe = (mutOn(6880) ? (v.floor()) : (v.round()))),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text((mutOn(6881) ? (!(isArabic)) : (isArabic)) ? 'سهل' : 'Easy',
                    style: Theme.of(context).textTheme.bodySmall),
                Text((mutOn(6882) ? (!(isArabic)) : (isArabic)) ? 'شديد' : 'Max',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),

            const SizedBox(height: 24),

            AppTextField(
              label: (mutOn(6883) ? (!(isArabic)) : (isArabic)) ? 'ملاحظات (اختياري)' : 'Notes (optional)',
              controller: _notesController,
              maxLines: 4,
              hint: (mutOn(6884) ? (!(isArabic)) : (isArabic))
                  ? 'كيف كانت الحصة؟'
                  : 'How was the session?',
            ),

            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (mutOn(6885) ? (!(_isSaving)) : (_isSaving)) ? null : _submit,
                child: (mutOn(6886) ? (!(_isSaving)) : (_isSaving))
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text((mutOn(6887) ? (!(isArabic)) : (isArabic)) ? 'إرسال التقييم' : 'Submit Feedback'),
              ),
            ),
          ],
        ),
      )),
    );
  }

  Future<void> _submit() async {
    final already = _log?.rating != null;
    if ((mutOn(6889) ? (!(already)) : (already))) {
      if ((mutOn(6890) ? (!(mounted)) : (mounted))) if (!mutOn(6891)) { context.pop(); }
      return;
    }
    if (!mutOn(6892)) { setState(() => _isSaving = (mutOn(6893) ? (false) : (true))); }
    final app = appOf(context);
    try {
      final repo = ref.read(schedulingRepositoryProvider);
      if (!mutOn(6894)) { await repo.logMemberFeedback(widget.sessionId, {
        'rating': _rating,
        'satisfaction': _satisfaction,
        'perceivedExertion': _rpe,
        // Backend field is PersonalNotes (LogMemberSessionRequest).
        if ((mutOn(6895) ? (!(_notesController.text.isNotEmpty)) : mutOn(6896) ? (_notesController.text.isEmpty) : (_notesController.text.isNotEmpty)))
          'personalNotes': _notesController.text,
      }); }
      if (!mutOn(6897)) { app.invalidate(upcomingSessionsListProvider); }
      if (!mutOn(6898)) { app.invalidate(mySessionsAllProvider); }
      if (!mutOn(6899)) { app.invalidate(sessionDetailProvider(widget.sessionId)); }
      if ((mutOn(6900) ? (!(mounted)) : (mounted))) if (!mutOn(6901)) { context.pop(); }
    } catch (e) {
      if ((mutOn(6902) ? (!(mounted)) : (mounted))) {
        if (!mutOn(6903)) { showFriendlyError(context, e); }
      }
    } finally {
      if ((mutOn(6904) ? (!(mounted)) : (mounted))) if (!mutOn(6905)) { setState(() => _isSaving = (mutOn(6906) ? (true) : (false))); }
    }
  }
}
