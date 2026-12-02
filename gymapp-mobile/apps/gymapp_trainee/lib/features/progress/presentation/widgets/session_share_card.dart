import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/providers.dart';

/// The member's gym name for the share card: the profile's gym, else the active membership's.
final shareGymNameProvider = Provider<String?>((ref) {
  final user = ref.watch(authProvider).valueOrNull?.user;
  final direct = user?.gymName?.trim();
  if (direct != null && direct.isNotEmpty) return direct;
  final memberships = user?.gymMemberships ?? const <GymMembershipModel>[];
  return memberships.map((m) => m.gymName?.trim()).whereType<String>().where((n) => n.isNotEmpty).firstOrNull;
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
    final record = h.recap.rows.where((r) => r.entry.isPersonalBest).firstOrNull;
    final text = Theme.of(context).textTheme;
    const muted = Color(0xFF94A3B8);
    return Directionality(
      textDirection: strings.isArabic ? TextDirection.rtl : TextDirection.ltr,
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
              Text(gymName.toUpperCase(),
                  key: const Key('share_gym_name'),
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
              const SizedBox(height: 4),
              Text(strings.longDate(session.date), textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: muted)),
              const Spacer(),
              if (record != null) ...[
                const Icon(Icons.emoji_events, color: AppColors.accentGold, size: 56),
                const SizedBox(height: 8),
                Text(strings.shareRecordTitle,
                    textAlign: TextAlign.center,
                    style: text.titleMedium?.copyWith(color: AppColors.accentGold, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(record.exercise.displayName(strings.isArabic),
                    textAlign: TextAlign.center, style: text.titleLarge?.copyWith(color: Colors.white)),
                FittedBox(
                  child: Text(strings.recordValue(PersonalRecord(exercise: record.exercise, entry: record.entry)),
                      style: text.displayMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
              ] else ...[
                Text(strings.shareSessionTitle,
                    textAlign: TextAlign.center,
                    style: text.titleMedium?.copyWith(color: AppColors.accentGold, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(strings.dayLabel(session.dayLabel),
                    textAlign: TextAlign.center, style: text.titleLarge?.copyWith(color: Colors.white)),
              ],
              if (h.totals.volume > 0) ...[
                const SizedBox(height: 16),
                FittedBox(
                  child: Text(strings.thousands(h.totals.volume),
                      style: text.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
                Text(strings.kgLifted, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: muted)),
                if (strings.sessionCars(h.totals.volume) != null)
                  Text(strings.sessionCars(h.totals.volume)!,
                      textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: const Color(0xFFFCD34D))),
              ],
              const Spacer(),
              const Divider(color: Color(0x33FFFFFF)),
              const SizedBox(height: 8),
              Text(strings.trainedAt(gymName, coachName),
                  key: const Key('share_trained_at'),
                  textAlign: TextAlign.center,
                  style: text.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a preview of the card with a Share button; Share renders it to PNG and hands it to
/// the OS share sheet.
Future<void> showSessionShareSheet(BuildContext context, SessionShareCard card) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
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
    setState(() => _busy = true);
    try {
      final render = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/session_${widget.card.session.sessionId}.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: widget.card.strings.trainedAt(widget.card.gymName, widget.card.coachName),
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } catch (_) {
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'تعذّرت المشاركة، حاول مرة أخرى' : 'Could not share, please try again'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.card.strings.isArabic;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                onPressed: _busy ? null : _share,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.ios_share),
                label: Text(isArabic ? 'شارك' : 'Share'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
