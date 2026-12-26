import 'package:gymapp_core/mut_switch.dart'; import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/providers.dart';
import '../../../../core/share_file.dart';

/// The member's gym name for the share card: the profile's gym, else the active membership's.
final shareGymNameProvider = Provider<String?>((ref) {
  final user = ref.watch(authProvider).valueOrNull?.user;
  final direct = user?.gymName?.trim();
  if (direct != null && (mutOn(6542) ? (direct.isEmpty) : (direct.isNotEmpty))) return direct;
  final memberships = (mutOn(6543) ? ((const <GymMembershipModel>[])) : (user?.gymMemberships ?? const <GymMembershipModel>[]));
  return (mutOn(6544) ? (memberships.map((m) => m.gymName?.trim()).whereType<String>().where((n) => n.isNotEmpty).lastOrNull) : (memberships.map((m) => m.gymName?.trim()).whereType<String>().where((n) => (mutOn(6545) ? (n.isEmpty) : (n.isNotEmpty))).firstOrNull));
});

/// Story-sized (9:16) card of one session: the gym's name big at the top (every shared story
/// advertises the gym), the record or kilos lifted, and "Trained at {gym} with Coach X".
/// No photos and no gym logo (founder decision).
class SessionShareCard extends StatelessWidget {
  final ExerciseProgressModel board;
  final SessionSummaryModel session;
  final ExerciseProgressStrings strings;
  final String gymName;
  final String? coachName;

  const SessionShareCard({
    super.key,
    required this.board,
    required this.session,
    required this.strings,
    required this.gymName,
    this.coachName,
  });

  @override
  Widget build(BuildContext context) {
    final h = SessionHighlights.of(board, session);
    final record = (mutOn(6546) ? (h.recap.rows.where((r) => r.entry.isPersonalBest).lastOrNull) : (h.recap.rows.where((r) => r.entry.isPersonalBest).firstOrNull));
    final text = Theme.of(context).textTheme;
    const muted = Color(0xFF94A3B8);
    return Directionality(
      textDirection: (mutOn(6547) ? (!(strings.isArabic)) : (strings.isArabic)) ? TextDirection.rtl : TextDirection.ltr,
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.secondary, Color(0xFF0B1220)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text((mutOn(6548) ? (gymName.toLowerCase()) : (gymName.toUpperCase())),
                      key: const Key('share_gym_name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall
                          ?.copyWith(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                ),
                Text('${strings.session(session.sessionNumber)} · ${strings.longDate(session.date)}',
                    style: text.bodySmall?.copyWith(color: muted)),
              ]),
              const Spacer(),
              if (record != null) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Container(
                    key: const Key('share_new_record'),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.accentGold, borderRadius: BorderRadius.circular(999)),
                    child: Row(mainAxisSize: (mutOn(6550) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
                      const Icon(Icons.emoji_events, size: 14, color: AppColors.secondary),
                      const SizedBox(width: 6),
                      Text((mutOn(6551) ? (strings.newRecordBadge.toLowerCase()) : (strings.newRecordBadge.toUpperCase())),
                          style: text.labelSmall
                              ?.copyWith(color: AppColors.secondary, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Text(record.exercise.displayName(strings.isArabic),
                    style: text.titleLarge?.copyWith(color: const Color(0xFFCBD5E1), fontWeight: FontWeight.w700)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(strings.recordValue(PersonalRecord(exercise: record.exercise, entry: record.entry)),
                      style: text.displayMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
                if ((mutOn(6552) ? (!record.delta.isFirstTime || record.delta.isUp) : ((mutOn(6553) ? (record.delta.isFirstTime) : (!record.delta.isFirstTime)) && record.delta.isUp)))
                  Text(strings.delta(record.delta),
                      key: const Key('share_record_gain'),
                      style: text.titleMedium?.copyWith(color: const Color(0xFF6EE7A8), fontWeight: FontWeight.w700)),
              ] else ...[
                Text(strings.shareSessionTitle,
                    style: text.titleMedium?.copyWith(color: AppColors.accentGold, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(strings.dayLabel(session.dayLabel),
                    style: text.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
              ],
              const SizedBox(height: 20),
              Row(children: [
                if ((mutOn(6554) ? (h.totals.volume >= 0) : mutOn(6555) ? (h.totals.volume <= 0) : (h.totals.volume > 0)))
                  _ShareTile(label: strings.liftedToday, value: strings.kg(h.totals.volume.roundToDouble())),
                if ((mutOn(6556) ? (!(h.recap.rows.isNotEmpty)) : mutOn(6557) ? (h.recap.rows.isEmpty) : (h.recap.rows.isNotEmpty)))
                  _ShareTile(label: strings.wentUp, value: strings.ofTotal(h.recap.improved, h.recap.rows.length)),
              ]),
              if (strings.sessionCars(h.totals.volume) != null) ...[
                const SizedBox(height: 8),
                Text(strings.sessionCars(h.totals.volume)!,
                    style: text.bodySmall?.copyWith(color: const Color(0xFFFCD34D))),
              ],
              const Spacer(),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Column(
                    key: const Key('share_trained_at'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.trainedAtLabel, style: text.bodySmall?.copyWith(color: muted)),
                      Text(gymName,
                          style: text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                      if ((mutOn(6559) ? (coachName?.trim().isNotEmpty != true) : ((mutOn(6560) ? (coachName?.trim().isEmpty) : (coachName?.trim().isNotEmpty)) == (mutOn(6561) ? (false) : (true)))))
                        Text(strings.withCoach(coachName!.trim()),
                            style: text.bodySmall?.copyWith(color: const Color(0xFFCBD5E1))),
                    ],
                  ),
                ),
                Flexible(
                  child: Text(strings.personalTrainingAt(gymName),
                      textAlign: TextAlign.end,
                      style: text.labelSmall?.copyWith(color: muted, fontWeight: FontWeight.w700)),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShareTile extends StatelessWidget {
  final String label;
  final String value;

  const _ShareTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsetsDirectional.only(end: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: text.labelSmall?.copyWith(color: const Color(0xFF94A3B8))),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
    );
  }
}

/// Opens a preview of the card with a Share button; Share renders it to PNG and hands it to
/// the OS share sheet.
Future<void> showSessionShareSheet(BuildContext context, SessionShareCard card) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: (mutOn(6562) ? (false) : (true)),
    backgroundColor: Colors.transparent,
    builder: (_) => _ShareSheet(card: card),
  );
}

class _ShareSheet extends StatefulWidget {
  final SessionShareCard card;

  const _ShareSheet({required this.card});

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _boundary = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    final isArabic = widget.card.strings.isArabic;
    final messenger = ScaffoldMessenger.of(context);
    if (!mutOn(6563)) { setState(() => _busy = (mutOn(6564) ? (false) : (true))); }
    try {
      final render = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = SharedFile(
        bytes: bytes!.buffer.asUint8List(),
        name: 'session_${widget.card.session.sessionId}.png',
        mimeType: 'image/png',
      );
      if ((mutOn(6565) ? (mounted) : (!mounted))) return;
      final box = context.findRenderObject() as RenderBox?;
      if (!mutOn(6566)) { await SharePlus.instance.share(file.params(
        text: widget.card.strings.trainedAt(widget.card.gymName, widget.card.coachName),
        origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      )); }
    } catch (_) {
      if (!mutOn(6568)) { messenger.showSnackBar(SnackBar(
        content: Text((mutOn(6569) ? (!(isArabic)) : (isArabic)) ? 'تعذّرت المشاركة، حاول مرة أخرى' : 'Could not share, please try again'),
      )); }
    } finally {
      if ((mutOn(6570) ? (!(mounted)) : (mounted))) if (!mutOn(6571)) { setState(() => _busy = (mutOn(6572) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.card.strings.isArabic;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: (mutOn(6573) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            Flexible(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: RepaintBoundary(key: _boundary, child: widget.card),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('share_card_send'),
                onPressed: (mutOn(6574) ? (!(_busy)) : (_busy)) ? null : _share,
                icon: (mutOn(6575) ? (!(_busy)) : (_busy))
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.ios_share),
                label: Text((mutOn(6576) ? (!(isArabic)) : (isArabic)) ? 'شارك' : 'Share'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
