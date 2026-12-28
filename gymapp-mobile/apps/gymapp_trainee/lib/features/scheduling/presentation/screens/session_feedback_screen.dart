import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/scheduling_providers.dart';
import '../widgets/feel_choices.dart';
import '../../../../core/friendly_error.dart';
import '../../../../core/reloads.dart';

/// What is still open for the member to say about a session: stars once (where the gym rates its
/// coaches) and one note. How it felt is asked here only when they have not said it yet.
extension StillToSay on SessionMemberLogModel? {
  bool get hasNote => this?.personalNotes?.trim().isNotEmpty ?? false;
  bool canRate({required bool ratingsOn}) => ratingsOn && this?.rating == null;
  bool isComplete({required bool ratingsOn}) => hasNote && !canRate(ratingsOn: ratingsOn);
}

/// Whether the member is asked for stars at all in this gym.
final coachRatingsOnProvider = Provider.autoDispose<bool>(
    (ref) => ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptCoachRatings));

/// The member's words to the coach about one session. Nothing is filled in for them.
class SessionFeedbackScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const SessionFeedbackScreen({super.key, required this.sessionId});

  @override
  ConsumerState<SessionFeedbackScreen> createState() => _SessionFeedbackScreenState();
}

class _SessionFeedbackScreenState extends ConsumerState<SessionFeedbackScreen> {
  int? _rating;
  int? _satisfaction;
  int? _exertion;
  final _note = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String _t(String ar, String en) => Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  @override
  Widget build(BuildContext context) {
    final ratingsOn = ref.watch(coachRatingsOnProvider);
    final session = ref.watch(sessionDetailProvider(widget.sessionId));
    final said = session.valueOrNull?.memberLog;
    return Scaffold(
      appBar: AppBar(title: Text(ratingsOn ? _t('تقييم الحصة', 'Session feedback') : _t('ملاحظة لمدربك', 'A note to your coach'))),
      body: TabletBody(
        child: session.isLoading && !session.hasValue
            ? const Center(child: CircularProgressIndicator())
            : said.isComplete(ratingsOn: ratingsOn)
                ? _AlreadySaid(note: said!.personalNotes!)
                : _form(said, canRate: said.canRate(ratingsOn: ratingsOn)),
      ),
    );
  }

  Widget _form(SessionMemberLogModel? said, {required bool canRate}) {
    final exertion = said?.perceivedExertion ?? _exertion;
    final hasSomething = _rating != null || _note.text.trim().isNotEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canRate) ..._stars(),
          if (said?.perceivedExertion == null) ...[
            _Title(_t('الحصة كانت عاملة إزاي؟', 'How did it feel?')),
            FeelChoices(picked: _exertion, onPick: (feel) => setState(() => _exertion = feel.exertion)),
            const SizedBox(height: 24),
          ],
          if (!said.hasNote)
            AppTextField(
              label: _t('ملاحظة لمدربك (اختياري)', 'A note to your coach (optional)'),
              controller: _note,
              maxLines: 4,
              hint: _t('حاجة وجعتك؟ حاجة عجبتك؟ مدربك هيقراها.', 'Anything that hurt? Anything you liked? Your coach will read it.'),
            ),
          const SizedBox(height: 32),
          FilledButton(
            onPressed: _isSaving || exertion == null || !hasSomething ? null : () => _submit(exertion),
            child: _isSaving
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(_t('ابعت لمدربك', 'Send to your coach')),
          ),
        ],
      ),
    );
  }

  List<Widget> _stars() => [
        _Title(_t('تقييم المدرب', 'Rate your coach')),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var star = 1; star <= 5; star++)
              IconButton(
                key: Key('star_$star'),
                tooltip: _t('$star من 5', '$star of 5'),
                icon: Icon(star <= (_rating ?? 0) ? Icons.star : Icons.star_border, color: Colors.amber, size: 36),
                onPressed: () => setState(() => _rating = star),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _Title(_t('الرضا عن الحصة', 'How happy are you with the session?')),
        Slider(
          value: (_satisfaction ?? 3).toDouble(),
          min: 1,
          max: 5,
          divisions: 4,
          label: '${_satisfaction ?? 3}',
          onChanged: (v) => setState(() => _satisfaction = v.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final end in [_t('مش مبسوط', 'Poor'), _t('ممتازة', 'Excellent')])
              Text(end, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 24),
      ];

  Future<void> _submit(int exertion) async {
    setState(() => _isSaving = true);
    final app = appOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final thanks = _t('شكرًا، وصل رأيك لمدربك', 'Thanks, sent to your coach');
    final note = _note.text.trim();
    try {
      await ref.read(schedulingRepositoryProvider).logMemberFeedback(widget.sessionId, {
        if (_rating != null) 'rating': _rating,
        if (_satisfaction != null) 'satisfaction': _satisfaction,
        'perceivedExertion': exertion,
        // Backend field is PersonalNotes (LogMemberSessionRequest).
        if (note.isNotEmpty) 'personalNotes': note,
      });
      app
        ..invalidate(upcomingSessionsListProvider)
        ..invalidate(mySessionsAllProvider)
        ..invalidate(sessionDetailProvider(widget.sessionId));
      messenger.showSnackBar(SnackBar(content: Text(thanks)));
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showFriendlyError(context, e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      );
}

/// The note as it was sent: the member sees what their coach reads.
class _AlreadySaid extends StatelessWidget {
  final String note;

  const _AlreadySaid({required this.note});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(isArabic ? 'رأيك في الحصة دي وصل لمدربك' : 'Your coach has your note about this session',
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Text(isArabic ? '«$note»' : '"$note"', textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}
