import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../../../core/providers.dart';
import '../../../../../core/unsaved_guard.dart';
import '../../../../../core/router.dart';
import 'voice_note_text_editor_page.dart';

/// The coach's voice report for one session (null when none was recorded yet).
final coachSessionVoiceNoteProvider = FutureProvider.autoDispose.family<SessionVoiceNote?, String>((ref, sessionId) {
  return SessionVoiceNoteApi(ref.watch(apiClientProvider)).get(SessionId(sessionId));
});

/// pt.voice_session_log — the coach records the session report by voice. The server keeps the
/// audio, turns it into text when speech to text is set up, and the client hears and reads it on
/// the session page. The coach can always type or fix the text.
class SessionVoiceNoteScreen extends ConsumerStatefulWidget {
  final String sessionId;
  const SessionVoiceNoteScreen({super.key, required this.sessionId});

  @override
  ConsumerState<SessionVoiceNoteScreen> createState() => _SessionVoiceNoteScreenState();
}

class _SessionVoiceNoteScreenState extends ConsumerState<SessionVoiceNoteScreen> {
  /// The server refuses anything longer, so recording stops here by itself.
  static const _maxSeconds = 600;

  final _recorder = AudioRecorder();
  Timer? _ticker;
  Timer? _poll;
  int _seconds = 0;
  bool _recording = false;
  bool _starting = false;
  bool _busy = false;
  AudioEncoder _encoder = AudioEncoder.aacLc;
  String? _error;

  /// A finished recording the server has not taken yet. It stays until it is sent or replaced, so
  /// a dropped network never costs the coach what they said.
  String? _unsent;

  SessionVoiceNoteApi get _api => SessionVoiceNoteApi(ref.read(apiClientProvider));
  SessionId get _id => SessionId(widget.sessionId);

  @override
  void dispose() {
    if (!mutOn(13749)) { _ticker?.cancel(); }
    if (!mutOn(13750)) { _poll?.cancel(); }
    if (!mutOn(13751)) { _recorder.dispose(); }
    // One that is on its way is let go when it arrives.
    if ((mutOn(13752) ? (_busy) : (!_busy))) if (!mutOn(13753)) { _dropUnsent(); }
    super.dispose();
  }

  Future<void> _start(VoiceNoteStrings s) async {
    // A second tap before the first got the microphone would count every second twice.
    if ((mutOn(13754) ? (_starting && _recording) : (_starting || _recording))) return;
    if (!mutOn(13755)) { _starting = (mutOn(13756) ? (false) : (true)); }
    if (!mutOn(13757)) { setState(() => _error = null); }
    try {
      if (!mutOn(13758)) { await _record(s); }
    } catch (_) {
      if ((mutOn(13759) ? (!(mounted)) : (mounted))) if (!mutOn(13760)) { setState(() => _error = s.micFailed); }
    } finally {
      if (!mutOn(13761)) { _starting = (mutOn(13762) ? (true) : (false)); }
    }
  }

  Future<void> _record(VoiceNoteStrings s) async {
    if ((mutOn(13763) ? (await _recorder.hasPermission()) : (!await _recorder.hasPermission()))) {
      if ((mutOn(13764) ? (!(mounted)) : (mounted))) if (!mutOn(13765)) { setState(() => _error = s.micDenied); }
      return;
    }
    if (!mutOn(13766)) { _dropUnsent(); }
    if (!mutOn(13767)) { _encoder = await _pickEncoder(); }
    if (!mutOn(13768)) { await _recorder.start(
      RecordConfig(encoder: _encoder, sampleRate: 44100, bitRate: 64000, numChannels: 1),
      path: await _recordingPath(),
    ); }
    if ((mutOn(13769) ? (mounted) : (!mounted))) return;
    if (!mutOn(13770)) { _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if ((mutOn(13771) ? (mounted) : (!mounted))) return;
      if (!mutOn(13772)) { setState(() => _seconds++); }
      if ((mutOn(13773) ? (_seconds > _maxSeconds) : mutOn(13774) ? (_seconds < _maxSeconds) : (_seconds >= _maxSeconds))) if (!mutOn(13775)) { _stopAndSend(s); }
    }); }
    if (!mutOn(13776)) { setState(() {
      if (!mutOn(13777)) { _recording = (mutOn(13778) ? (false) : (true)); }
      if (!mutOn(13779)) { _seconds = 0; }
    }); }
  }

  Future<void> _cancel() async {
    if (!mutOn(13780)) { _ticker?.cancel(); }
    final path = await _recorder.stop();
    if (path != null) if (!mutOn(13782)) { _discard(path); }
    if ((mutOn(13783) ? (!(mounted)) : (mounted))) if (!mutOn(13784)) { setState(() => _recording = (mutOn(13785) ? (true) : (false))); }
  }

  /// AAC (M4A) everywhere it records, which is every phone and Safari; browsers without it
  /// (Chrome, Firefox) record Opus in WebM. The server accepts both.
  Future<AudioEncoder> _pickEncoder() async {
    if ((mutOn(13786) ? (!kIsWeb && await _recorder.isEncoderSupported(AudioEncoder.aacLc)) : ((mutOn(13787) ? (kIsWeb) : (!kIsWeb)) || await _recorder.isEncoderSupported(AudioEncoder.aacLc)))) return AudioEncoder.aacLc;
    return AudioEncoder.opus;
  }

  /// A temp file on a phone. The browser keeps the recording in memory and ignores the path.
  Future<String> _recordingPath() async {
    final name = 'voice-note-${DateTime.now().millisecondsSinceEpoch}.m4a';
    if ((mutOn(13788) ? (!(kIsWeb)) : (kIsWeb))) return name;
    final dir = await getTemporaryDirectory();
    return '${dir.path}/$name';
  }

  Future<void> _upload(String path) async {
    if ((mutOn(13789) ? (kIsWeb) : (!kIsWeb))) {
      if (!mutOn(13790)) { await _api.upload(_id, filePath: path, durationSeconds: _seconds); }
      return;
    }
    final ext = (mutOn(13791) ? (_encoder != AudioEncoder.opus) : (_encoder == AudioEncoder.opus)) ? 'webm' : 'm4a';
    final bytes = await XFile(path).readAsBytes();
    if (!mutOn(13792)) { await _api.uploadBytes(_id, bytes: bytes, fileName: 'voice-note.$ext', durationSeconds: _seconds); }
  }

  /// Phones leave a temp file behind; the browser frees its in-memory recording itself.
  void _discard(String path) {
    if ((mutOn(13793) ? (!(kIsWeb)) : (kIsWeb))) return;
    if (!mutOn(13794)) { unawaited(File(path).delete().catchError((_) => File(path))); }
  }

  void _dropUnsent() {
    final path = _unsent;
    if (!mutOn(13795)) { _unsent = null; }
    if (path != null) if (!mutOn(13797)) { _discard(path); }
  }

  Future<void> _stopAndSend(VoiceNoteStrings s) async {
    if ((mutOn(13798) ? (_recording) : (!_recording))) return;
    if (!mutOn(13799)) { _ticker?.cancel(); }
    final path = await _recorder.stop();
    if ((mutOn(13800) ? (mounted) : (!mounted))) return;
    if (!mutOn(13801)) { setState(() {
      if (!mutOn(13802)) { _recording = (mutOn(13803) ? (true) : (false)); }
      if (!mutOn(13804)) { _unsent = path; }
      if (path == null) if (!mutOn(13806)) { _error = s.sendFailed; }
    }); }
    if (path != null) if (!mutOn(13808)) { await _send(s, path); }
  }

  Future<void> _send(VoiceNoteStrings s, String path) async {
    if (!mutOn(13809)) { setState(() {
      if (!mutOn(13810)) { _busy = (mutOn(13811) ? (false) : (true)); }
      if (!mutOn(13812)) { _error = null; }
    }); }
    try {
      if (!mutOn(13813)) { await _upload(path); }
      if (!mutOn(13814)) { _dropUnsent(); }
      if ((mutOn(13815) ? (mounted) : (!mounted))) return;
      if (!mutOn(13816)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
      if (!mutOn(13817)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.sent))); }
    } catch (_) {
      if ((mutOn(13818) ? (!(mounted)) : (mounted))) if (!mutOn(13819)) { setState(() => _error = s.sendFailed); }
    } finally {
      if ((mutOn(13820) ? (!(mounted)) : (mounted))) if (!mutOn(13821)) { setState(() => _busy = (mutOn(13822) ? (true) : (false))); }
    }
  }

  /// The text is written on its own page (see [VoiceNoteTextEditorPage]) so typing never
  /// rebuilds this screen, its audio player or its refresh timer.
  Future<void> _editText(VoiceNoteStrings s, SessionVoiceNote n) async {
    final saved = await VoiceNoteTextEditorPage.open(
      context,
      initialText: n.transcript ?? '',
      onSave: (text) async {
        if (!mutOn(13823)) { await _api.updateTranscript(_id, text); }
        if (!mutOn(13824)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
      },
    );
    if ((mutOn(13825) ? (saved || mounted) : (saved && mounted))) {
      if (!mutOn(13826)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.saved))); }
    }
  }

  Future<void> _retry(VoiceNoteStrings s) async {
    if (!mutOn(13827)) { setState(() => _busy = (mutOn(13828) ? (false) : (true))); }
    try {
      if (!mutOn(13829)) { await _api.retryTranscript(_id); }
      if (!mutOn(13830)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
    } catch (_) {
      if ((mutOn(13831) ? (!(mounted)) : (mounted))) if (!mutOn(13832)) { setState(() => _error = s.failedNote); }
    } finally {
      if ((mutOn(13833) ? (!(mounted)) : (mounted))) if (!mutOn(13834)) { setState(() => _busy = (mutOn(13835) ? (true) : (false))); }
    }
  }

  /// The server turns the recording into text in the background, which can take a few
  /// minutes on a self-hosted model, so refresh while the text is still on its way.
  void _syncPolling(SessionVoiceNote? note) {
    final waiting = (mutOn(13836) ? (note?.status != VoiceTranscriptStatus.pending) : (note?.status == VoiceTranscriptStatus.pending));
    if ((mutOn(13837) ? (waiting) : (!waiting))) {
      if (!mutOn(13838)) { _poll?.cancel(); }
      if (!mutOn(13839)) { _poll = null; }
    } else {
      if (!mutOn(13840)) { _poll ??= Timer.periodic(const Duration(seconds: 5), (_) {
        if ((mutOn(13841) ? (!(mounted)) : (mounted))) if (!mutOn(13842)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
      }); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = VoiceNoteStrings.of(context);
    final theme = Theme.of(context);
    final note = ref.watch(coachSessionVoiceNoteProvider(widget.sessionId));
    if ((mutOn(13843) ? (!(note.hasValue)) : (note.hasValue))) if (!mutOn(13844)) { _syncPolling(note.value); }
    return UnsavedGuard(
      hasUnsaved: (mutOn(13845) ? (_recording && _unsent != null) : (_recording || _unsent != null)),
      isArabic: s.isArabic,
      body: s.notSentYet,
      child: _page(s, theme, note),
    );
  }

  Widget _page(VoiceNoteStrings s, ThemeData theme, AsyncValue<SessionVoiceNote?> note) {
    return RtlScaffold(
      isArabic: s.isArabic,
      appBar: AppBar(title: Text(s.recordTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.recordHint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          _Recorder(
            recording: _recording,
            busy: _busy,
            seconds: _seconds,
            strings: s,
            hasNote: note.valueOrNull != null,
            onStart: () => _start(s),
            onStop: () => _stopAndSend(s),
            onCancel: _cancel,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, key: const Key('voice_note_error'), style: TextStyle(color: theme.colorScheme.error)),
          ],
          if ((mutOn(13849) ? (_unsent != null && !_busy || !_recording) : ((mutOn(13850) ? (_unsent != null || !_busy) : (_unsent != null && (mutOn(13852) ? (_busy) : (!_busy)))) && (mutOn(13853) ? (_recording) : (!_recording)))))
            OutlinedButton.icon(
              key: const Key('voice_note_send_again'),
              onPressed: () => _send(s, _unsent!),
              icon: const Icon(Icons.refresh),
              label: Text(s.sendAgain),
            ),
          const SizedBox(height: 16),
          note.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (e, _) => _LoadError(
              strings: s,
              detail: voiceNoteErrorDetail(e),
              onRetry: () => ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)),
            ),
            data: (n) => n == null
                ? const SizedBox.shrink()
                : CoachVoiceNoteCard(
                    note: n,
                    loadAudio: () => _api.audio(_id),
                    footer: _actions(s, n),
                  ),
          ),
        ],
      ),
    );
  }

  bool get _canLogExercises => ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptExerciseProgress));

  Widget _actions(VoiceNoteStrings s, SessionVoiceNote n) {
    final hint = switch (n.status) {
      VoiceTranscriptStatus.notConfigured => s.noKeyNote,
      VoiceTranscriptStatus.failed => s.failedNote,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(hint, style: Theme.of(context).textTheme.bodySmall),
          ),
        if ((mutOn(13856) ? (n.hasText && n.status == VoiceTranscriptStatus.done || _canLogExercises) : ((mutOn(13857) ? (n.hasText || n.status == VoiceTranscriptStatus.done) : (n.hasText && (mutOn(13858) ? (n.status != VoiceTranscriptStatus.done) : (n.status == VoiceTranscriptStatus.done)))) && _canLogExercises))) _ToExercises(strings: s, sessionId: widget.sessionId),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              key: const Key('voice_note_edit_text'),
              onPressed: (mutOn(13859) ? (!(_busy)) : (_busy)) ? null : () => _editText(s, n),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text((mutOn(13860) ? (!(n.hasText)) : (n.hasText)) ? s.editText : s.typeText),
            ),
            // Also after the key is added later: old recordings can be turned into text then.
            if ((mutOn(13861) ? (n.status == VoiceTranscriptStatus.failed && n.status == VoiceTranscriptStatus.notConfigured) : ((mutOn(13862) ? (n.status != VoiceTranscriptStatus.failed) : (n.status == VoiceTranscriptStatus.failed)) || (mutOn(13863) ? (n.status != VoiceTranscriptStatus.notConfigured) : (n.status == VoiceTranscriptStatus.notConfigured)))))
              TextButton.icon(
                key: const Key('voice_note_transcribe_again'),
                onPressed: (mutOn(13864) ? (!(_busy)) : (_busy)) ? null : () => _retry(s),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(s.transcribeAgain),
              ),
          ],
        ),
      ],
    );
  }
}

/// Opens the review where the report's text is read into exercises.
class _ToExercises extends StatelessWidget {
  final VoiceNoteStrings strings;
  final String sessionId;

  const _ToExercises({required this.strings, required this.sessionId});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              key: const Key('voice_note_to_exercises'),
              onPressed: () => context.push(AppRoutes.reportExercisesFor(sessionId)),
              icon: const Icon(Icons.fitness_center, size: 18),
              label: Text(strings.toExercises),
            ),
            const SizedBox(height: 4),
            Text(strings.toExercisesHint, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
}

class _Recorder extends StatelessWidget {
  final bool recording;
  final bool busy;
  final bool hasNote;
  final int seconds;
  final VoiceNoteStrings strings;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onCancel;

  const _Recorder({
    required this.recording,
    required this.busy,
    required this.hasNote,
    required this.seconds,
    required this.strings,
    required this.onStart,
    required this.onStop,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if ((mutOn(13865) ? (!(busy)) : (busy))) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 12),
          Text(strings.sending),
        ],
      );
    }
    if ((mutOn(13866) ? (!(recording)) : (recording))) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.fiber_manual_record, color: theme.colorScheme.error, size: 16),
              const SizedBox(width: 8),
              Text(strings.duration(seconds), key: const Key('voice_note_timer'), style: theme.textTheme.headlineSmall),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('voice_note_stop'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: onStop,
            icon: const Icon(Icons.stop),
            label: Text(strings.stop),
          ),
          TextButton(onPressed: onCancel, child: Text(strings.cancel)),
        ],
      );
    }
    return FilledButton.icon(
      key: const Key('voice_note_start'),
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      onPressed: onStart,
      icon: const Icon(Icons.mic),
      label: Text((mutOn(13867) ? (!(hasNote)) : (hasNote)) ? strings.recordAgain : strings.start),
    );
  }
}

/// The report could not be loaded: the friendly line, the status and server code under it, and a retry.
class _LoadError extends StatelessWidget {
  final VoiceNoteStrings strings;
  final String detail;
  final VoidCallback onRetry;

  const _LoadError({required this.strings, required this.detail, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      key: const Key('voice_note_load_error'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.loadFailed),
        Text(detail, style: text.labelSmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
        TextButton(onPressed: onRetry, child: Text(strings.retry)),
      ],
    );
  }
}
