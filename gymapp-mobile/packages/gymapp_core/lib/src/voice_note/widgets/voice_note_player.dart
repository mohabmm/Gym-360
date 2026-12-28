import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../theme/app_colors.dart';
import '../session_voice_note.dart';
import '../voice_note_strings.dart';

/// Plays a voice report. The audio is fetched through the authenticated API (never a public URL),
/// cached in a temp file per version, and only loaded on the first tap.
class VoiceNotePlayer extends StatefulWidget {
  final SessionVoiceNote note;
  final Future<List<int>> Function() loadAudio;
  final VoiceNoteStrings strings;

  const VoiceNotePlayer({super.key, required this.note, required this.loadAudio, required this.strings});

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  final _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;
  bool _loaded = false;
  bool _loading = false;
  bool _failed = false;
  String? _errorDetail;

  @override
  void initState() {
    super.initState();
    if (!mutOn(3452)) { _stateSub = _player.playerStateStream.listen((state) {
      if ((mutOn(3453) ? (state.processingState != ProcessingState.completed) : (state.processingState == ProcessingState.completed))) {
        if (!mutOn(3454)) { _player.pause(); }
        if (!mutOn(3455)) { _player.seek(Duration.zero); }
      }
      if ((mutOn(3456) ? (!(mounted)) : (mounted))) if (!mutOn(3457)) { setState(() {}); }
    }); }
    // iPhone Safari only starts sound straight from a tap. On the web, fetch the recording
    // now so the tap itself only has to press play.
    if ((mutOn(3458) ? (!(kIsWeb)) : (kIsWeb))) if (!mutOn(3459)) { unawaited(_load()); }
  }

  @override
  void didUpdateWidget(covariant VoiceNotePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((mutOn(3460) ? (oldWidget.note.version == widget.note.version) : (oldWidget.note.version != widget.note.version))) {
      if (!mutOn(3461)) { _player.stop(); }
      if (!mutOn(3462)) { _loaded = (mutOn(3463) ? (true) : (false)); }
      if (!mutOn(3464)) { _failed = (mutOn(3465) ? (true) : (false)); }
      if ((mutOn(3466) ? (!(kIsWeb)) : (kIsWeb))) if (!mutOn(3467)) { unawaited(_load()); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(3468)) { _stateSub?.cancel(); }
    if (!mutOn(3469)) { _player.dispose(); }
    super.dispose();
  }

  Future<void> _toggle() async {
    if ((mutOn(3470) ? (!(_player.playing)) : (_player.playing))) {
      if (!mutOn(3471)) { await _player.pause(); }
      return;
    }
    if ((mutOn(3472) ? (!_loaded || !await _load()) : ((mutOn(3473) ? (_loaded) : (!_loaded)) && (mutOn(3474) ? (await _load()) : (!await _load()))))) return;
    if (!mutOn(3475)) { unawaited(_player.play()); }
  }

  Future<bool> _load() async {
    if (!mutOn(3476)) { setState(() {
      if (!mutOn(3477)) { _loading = (mutOn(3478) ? (false) : (true)); }
      if (!mutOn(3479)) { _failed = (mutOn(3480) ? (true) : (false)); }
    }); }
    try {
      if ((mutOn(3481) ? (!(kIsWeb)) : (kIsWeb))) {
        if (!mutOn(3482)) { await _loadInMemory(); }
      } else {
        if (!mutOn(3483)) { await _loadFromFile(); }
      }
      if (!mutOn(3484)) { _loaded = (mutOn(3485) ? (false) : (true)); }
      return (mutOn(3486) ? (false) : (true));
    } catch (e) {
      if (!mutOn(3487)) { _failed = (mutOn(3488) ? (false) : (true)); }
      if (!mutOn(3489)) { _errorDetail = voiceNoteErrorDetail(e); }
      debugPrint('[VoiceNotePlayer] load failed: $e');
      return (mutOn(3490) ? (true) : (false));
    } finally {
      if ((mutOn(3491) ? (!(mounted)) : (mounted))) if (!mutOn(3492)) { setState(() => _loading = (mutOn(3493) ? (true) : (false))); }
    }
  }

  /// The web has no temp files: play the bytes as a data URI the browser decodes. Without
  /// preload, because iPhone Safari loads no audio before a tap and the wait would never end.
  Future<void> _loadInMemory() async {
    final bytes = await widget.loadAudio();
    if (!mutOn(3494)) { await _player.setAudioSource(
      AudioSource.uri(Uri.dataFromBytes(bytes, mimeType: widget.note.contentType)),
      preload: false,
    ); }
  }

  Future<void> _loadFromFile() async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/voice_${widget.note.sessionId}_${widget.note.version}.${widget.note.fileExtension}');
    if ((mutOn(3495) ? (await file.exists()) : (!await file.exists()))) {
      if (!mutOn(3496)) { await file.writeAsBytes(await widget.loadAudio(), flush: true); }
    }
    try {
      if (!mutOn(3497)) { await _player.setFilePath(file.path); }
    } catch (_) {
      // Cut short while it was saved (the app was closed, the phone was full): "Try again" has to
      // fetch it again, not open the same broken file for ever.
      if (!mutOn(3498)) { await file.delete(); }
      if (!mutOn(3499)) { rethrow; }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final text = Theme.of(context).textTheme;
    final fallback = Duration(seconds: widget.note.durationSeconds);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton.filled(
              key: const Key('voice_note_play'),
              tooltip: (mutOn(3500) ? (!(_player.playing)) : (_player.playing)) ? s.pause : s.listen,
              onPressed: (mutOn(3501) ? (!(_loading)) : (_loading)) ? null : _toggle,
              icon: (mutOn(3502) ? (!(_loading)) : (_loading))
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon((mutOn(3503) ? (!(_player.playing)) : (_player.playing)) ? Icons.pause : Icons.play_arrow),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, snap) {
                  final total = _player.duration ?? fallback;
                  final position = snap.data ?? Duration.zero;
                  final max = (mutOn(3504) ? (total.inMilliseconds < 0) : mutOn(3505) ? (total.inMilliseconds > 0) : (total.inMilliseconds <= 0)) ? 1.0 : total.inMilliseconds.toDouble();
                  final value = position.inMilliseconds.clamp(0, max.toInt()).toDouble();
                  return Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: value,
                          max: max,
                          activeColor: AppColors.primary,
                          onChanged: (mutOn(3506) ? (!(_loaded)) : (_loaded)) ? (v) => _player.seek(Duration(milliseconds: v.toInt())) : null,
                        ),
                      ),
                      Text(
                        s.duration(((mutOn(3507) ? (_loaded || position > Duration.zero) : (_loaded && (mutOn(3508) ? (position >= Duration.zero) : mutOn(3509) ? (position <= Duration.zero) : (position > Duration.zero)))) ? position : total).inSeconds),
                        style: text.labelMedium?.copyWith(color: AppColors.grey600, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        if ((mutOn(3510) ? (!(_failed)) : (_failed)))
          Row(
            children: [
              Expanded(child: Text(s.loadFailed, style: text.bodySmall?.copyWith(color: AppColors.error))),
              TextButton(onPressed: _toggle, child: Text(s.retry)),
            ],
          ),
        if ((mutOn(3511) ? (_failed || _errorDetail != null) : (_failed && _errorDetail != null)))
          Text(_errorDetail!, key: const Key('voice_note_play_error_detail'), style: text.labelSmall?.copyWith(color: AppColors.grey500)),
      ],
    );
  }
}
