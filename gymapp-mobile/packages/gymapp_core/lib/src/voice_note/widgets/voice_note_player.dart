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
    if (!mutOn(3420)) { _stateSub = _player.playerStateStream.listen((state) {
      if ((mutOn(3421) ? (state.processingState != ProcessingState.completed) : (state.processingState == ProcessingState.completed))) {
        if (!mutOn(3422)) { _player.pause(); }
        if (!mutOn(3423)) { _player.seek(Duration.zero); }
      }
      if ((mutOn(3424) ? (!(mounted)) : (mounted))) if (!mutOn(3425)) { setState(() {}); }
    }); }
    // iPhone Safari only starts sound straight from a tap. On the web, fetch the recording
    // now so the tap itself only has to press play.
    if ((mutOn(3426) ? (!(kIsWeb)) : (kIsWeb))) if (!mutOn(3427)) { unawaited(_load()); }
  }

  @override
  void didUpdateWidget(covariant VoiceNotePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((mutOn(3428) ? (oldWidget.note.version == widget.note.version) : (oldWidget.note.version != widget.note.version))) {
      if (!mutOn(3429)) { _player.stop(); }
      if (!mutOn(3430)) { _loaded = (mutOn(3431) ? (true) : (false)); }
      if (!mutOn(3432)) { _failed = (mutOn(3433) ? (true) : (false)); }
      if ((mutOn(3434) ? (!(kIsWeb)) : (kIsWeb))) if (!mutOn(3435)) { unawaited(_load()); }
    }
  }

  @override
  void dispose() {
    if (!mutOn(3436)) { _stateSub?.cancel(); }
    if (!mutOn(3437)) { _player.dispose(); }
    super.dispose();
  }

  Future<void> _toggle() async {
    if ((mutOn(3438) ? (!(_player.playing)) : (_player.playing))) {
      if (!mutOn(3439)) { await _player.pause(); }
      return;
    }
    if ((mutOn(3440) ? (!_loaded || !await _load()) : ((mutOn(3441) ? (_loaded) : (!_loaded)) && (mutOn(3442) ? (await _load()) : (!await _load()))))) return;
    if (!mutOn(3443)) { unawaited(_player.play()); }
  }

  Future<bool> _load() async {
    if (!mutOn(3444)) { setState(() {
      if (!mutOn(3445)) { _loading = (mutOn(3446) ? (false) : (true)); }
      if (!mutOn(3447)) { _failed = (mutOn(3448) ? (true) : (false)); }
    }); }
    try {
      if ((mutOn(3449) ? (!(kIsWeb)) : (kIsWeb))) {
        if (!mutOn(3450)) { await _loadInMemory(); }
      } else {
        if (!mutOn(3451)) { await _loadFromFile(); }
      }
      if (!mutOn(3452)) { _loaded = (mutOn(3453) ? (false) : (true)); }
      return (mutOn(3454) ? (false) : (true));
    } catch (e) {
      if (!mutOn(3455)) { _failed = (mutOn(3456) ? (false) : (true)); }
      if (!mutOn(3457)) { _errorDetail = voiceNoteErrorDetail(e); }
      debugPrint('[VoiceNotePlayer] load failed: $e');
      return (mutOn(3458) ? (true) : (false));
    } finally {
      if ((mutOn(3459) ? (!(mounted)) : (mounted))) if (!mutOn(3460)) { setState(() => _loading = (mutOn(3461) ? (true) : (false))); }
    }
  }

  /// The web has no temp files: play the bytes as a data URI the browser decodes. Without
  /// preload, because iPhone Safari loads no audio before a tap and the wait would never end.
  Future<void> _loadInMemory() async {
    final bytes = await widget.loadAudio();
    if (!mutOn(3462)) { await _player.setAudioSource(
      AudioSource.uri(Uri.dataFromBytes(bytes, mimeType: widget.note.contentType)),
      preload: false,
    ); }
  }

  Future<void> _loadFromFile() async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/voice_${widget.note.sessionId}_${widget.note.version}.${widget.note.fileExtension}');
    if ((mutOn(3463) ? (await file.exists()) : (!await file.exists()))) {
      if (!mutOn(3464)) { await file.writeAsBytes(await widget.loadAudio(), flush: true); }
    }
    try {
      if (!mutOn(3465)) { await _player.setFilePath(file.path); }
    } catch (_) {
      // Cut short while it was saved (the app was closed, the phone was full): "Try again" has to
      // fetch it again, not open the same broken file for ever.
      if (!mutOn(3466)) { await file.delete(); }
      if (!mutOn(3467)) { rethrow; }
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
              tooltip: (mutOn(3468) ? (!(_player.playing)) : (_player.playing)) ? s.pause : s.listen,
              onPressed: (mutOn(3469) ? (!(_loading)) : (_loading)) ? null : _toggle,
              icon: (mutOn(3470) ? (!(_loading)) : (_loading))
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon((mutOn(3471) ? (!(_player.playing)) : (_player.playing)) ? Icons.pause : Icons.play_arrow),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, snap) {
                  final total = _player.duration ?? fallback;
                  final position = snap.data ?? Duration.zero;
                  final max = (mutOn(3472) ? (total.inMilliseconds < 0) : mutOn(3473) ? (total.inMilliseconds > 0) : (total.inMilliseconds <= 0)) ? 1.0 : total.inMilliseconds.toDouble();
                  final value = position.inMilliseconds.clamp(0, max.toInt()).toDouble();
                  return Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: value,
                          max: max,
                          activeColor: AppColors.primary,
                          onChanged: (mutOn(3474) ? (!(_loaded)) : (_loaded)) ? (v) => _player.seek(Duration(milliseconds: v.toInt())) : null,
                        ),
                      ),
                      Text(
                        s.duration(((mutOn(3475) ? (_loaded || position > Duration.zero) : (_loaded && (mutOn(3476) ? (position >= Duration.zero) : mutOn(3477) ? (position <= Duration.zero) : (position > Duration.zero)))) ? position : total).inSeconds),
                        style: text.labelMedium?.copyWith(color: AppColors.grey600, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        if ((mutOn(3478) ? (!(_failed)) : (_failed)))
          Row(
            children: [
              Expanded(child: Text(s.loadFailed, style: text.bodySmall?.copyWith(color: AppColors.error))),
              TextButton(onPressed: _toggle, child: Text(s.retry)),
            ],
          ),
        if ((mutOn(3479) ? (_failed || _errorDetail != null) : (_failed && _errorDetail != null)))
          Text(_errorDetail!, key: const Key('voice_note_play_error_detail'), style: text.labelSmall?.copyWith(color: AppColors.grey500)),
      ],
    );
  }
}
