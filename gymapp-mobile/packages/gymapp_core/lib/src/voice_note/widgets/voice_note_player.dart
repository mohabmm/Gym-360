import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../theme/app_colors.dart';
import '../../theme/surface_tones.dart';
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
    _stateSub = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _player.pause();
        _player.seek(Duration.zero);
      }
      if (mounted) setState(() {});
    });
    // iPhone Safari only starts sound straight from a tap. On the web, fetch the recording
    // now so the tap itself only has to press play.
    if (kIsWeb) unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant VoiceNotePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.version != widget.note.version) {
      _player.stop();
      _loaded = false;
      _failed = false;
      if (kIsWeb) unawaited(_load());
    }
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_player.playing) {
      await _player.pause();
      return;
    }
    if (!_loaded && !await _load()) return;
    unawaited(_player.play());
  }

  Future<bool> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      if (kIsWeb) {
        await _loadInMemory();
      } else {
        await _loadFromFile();
      }
      _loaded = true;
      return true;
    } catch (e) {
      _failed = true;
      _errorDetail = voiceNoteErrorDetail(e);
      debugPrint('[VoiceNotePlayer] load failed: $e');
      return false;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The web has no temp files: play the bytes as a data URI the browser decodes. Without
  /// preload, because iPhone Safari loads no audio before a tap and the wait would never end.
  Future<void> _loadInMemory() async {
    final bytes = await widget.loadAudio();
    await _player.setAudioSource(
      AudioSource.uri(Uri.dataFromBytes(bytes, mimeType: widget.note.contentType)),
      preload: false,
    );
  }

  Future<void> _loadFromFile() async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/voice_${widget.note.sessionId}_${widget.note.version}.${widget.note.fileExtension}');
    if (!await file.exists()) {
      await file.writeAsBytes(await widget.loadAudio(), flush: true);
    }
    try {
      await _player.setFilePath(file.path);
    } catch (_) {
      // Cut short while it was saved (the app was closed, the phone was full): "Try again" has to
      // fetch it again, not open the same broken file for ever.
      await file.delete();
      rethrow;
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
              tooltip: _player.playing ? s.pause : s.listen,
              onPressed: _loading ? null : _toggle,
              icon: _loading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_player.playing ? Icons.pause : Icons.play_arrow),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, snap) {
                  final total = _player.duration ?? fallback;
                  final position = snap.data ?? Duration.zero;
                  final max = total.inMilliseconds <= 0 ? 1.0 : total.inMilliseconds.toDouble();
                  final value = position.inMilliseconds.clamp(0, max.toInt()).toDouble();
                  return Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: value,
                          max: max,
                          activeColor: AppColors.primary,
                          onChanged: _loaded ? (v) => _player.seek(Duration(milliseconds: v.toInt())) : null,
                        ),
                      ),
                      Text(
                        s.duration((_loaded && position > Duration.zero ? position : total).inSeconds),
                        style: text.labelMedium?.copyWith(color: context.mutedText, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        if (_failed)
          Row(
            children: [
              Expanded(child: Text(s.loadFailed, style: text.bodySmall?.copyWith(color: AppColors.error))),
              TextButton(onPressed: _toggle, child: Text(s.retry)),
            ],
          ),
        if (_failed && _errorDetail != null)
          Text(_errorDetail!, key: const Key('voice_note_play_error_detail'), style: text.labelSmall?.copyWith(color: AppColors.grey500)),
      ],
    );
  }
}
