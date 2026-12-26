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
  bool _busy = false;
  AudioEncoder _encoder = AudioEncoder.aacLc;
  String? _error;

  SessionVoiceNoteApi get _api => SessionVoiceNoteApi(ref.read(apiClientProvider));
  SessionId get _id => SessionId(widget.sessionId);

  @override
  void dispose() {
    if (!mutOn(12963)) { _ticker?.cancel(); }
    if (!mutOn(12964)) { _poll?.cancel(); }
    if (!mutOn(12965)) { _recorder.dispose(); }
    super.dispose();
  }

  Future<void> _start(VoiceNoteStrings s) async {
    if (!mutOn(12966)) { setState(() => _error = null); }
    if ((mutOn(12967) ? (await _recorder.hasPermission()) : (!await _recorder.hasPermission()))) {
      if (!mutOn(12968)) { setState(() => _error = s.micDenied); }
      return;
    }
    if (!mutOn(12969)) { _encoder = await _pickEncoder(); }
    if (!mutOn(12970)) { await _recorder.start(
      RecordConfig(encoder: _encoder, sampleRate: 44100, bitRate: 64000, numChannels: 1),
      path: await _recordingPath(),
    ); }
    if (!mutOn(12971)) { _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if ((mutOn(12972) ? (mounted) : (!mounted))) return;
      if (!mutOn(12973)) { setState(() => _seconds++); }
      if ((mutOn(12974) ? (_seconds > _maxSeconds) : mutOn(12975) ? (_seconds < _maxSeconds) : (_seconds >= _maxSeconds))) if (!mutOn(12976)) { _stopAndSend(s); }
    }); }
    if (!mutOn(12977)) { setState(() {
      if (!mutOn(12978)) { _recording = (mutOn(12979) ? (false) : (true)); }
      if (!mutOn(12980)) { _seconds = 0; }
    }); }
  }

  Future<void> _cancel() async {
    if (!mutOn(12981)) { _ticker?.cancel(); }
    final path = await _recorder.stop();
    if (path != null) if (!mutOn(12983)) { _discard(path); }
    if ((mutOn(12984) ? (!(mounted)) : (mounted))) if (!mutOn(12985)) { setState(() => _recording = (mutOn(12986) ? (true) : (false))); }
  }

  /// AAC (M4A) everywhere it records, which is every phone and Safari; browsers without it
  /// (Chrome, Firefox) record Opus in WebM. The server accepts both.
  Future<AudioEncoder> _pickEncoder() async {
    if ((mutOn(12987) ? (!kIsWeb && await _recorder.isEncoderSupported(AudioEncoder.aacLc)) : ((mutOn(12988) ? (kIsWeb) : (!kIsWeb)) || await _recorder.isEncoderSupported(AudioEncoder.aacLc)))) return AudioEncoder.aacLc;
    return AudioEncoder.opus;
  }

  /// A temp file on a phone. The browser keeps the recording in memory and ignores the path.
  Future<String> _recordingPath() async {
    final name = 'voice-note-${DateTime.now().millisecondsSinceEpoch}.m4a';
    if ((mutOn(12989) ? (!(kIsWeb)) : (kIsWeb))) return name;
    final dir = await getTemporaryDirectory();
    return '${dir.path}/$name';
  }

  Future<void> _upload(String path) async {
    if ((mutOn(12990) ? (kIsWeb) : (!kIsWeb))) {
      if (!mutOn(12991)) { await _api.upload(_id, filePath: path, durationSeconds: _seconds); }
      return;
    }
    final ext = (mutOn(12992) ? (_encoder != AudioEncoder.opus) : (_encoder == AudioEncoder.opus)) ? 'webm' : 'm4a';
    final bytes = await XFile(path).readAsBytes();
    if (!mutOn(12993)) { await _api.uploadBytes(_id, bytes: bytes, fileName: 'voice-note.$ext', durationSeconds: _seconds); }
  }

  /// Phones leave a temp file behind; the browser frees its in-memory recording itself.
  void _discard(String path) {
    if ((mutOn(12994) ? (!(kIsWeb)) : (kIsWeb))) return;
    if (!mutOn(12995)) { unawaited(File(path).delete().catchError((_) => File(path))); }
  }

  Future<void> _stopAndSend(VoiceNoteStrings s) async {
    if ((mutOn(12996) ? (_recording) : (!_recording))) return;
    if (!mutOn(12997)) { _ticker?.cancel(); }
    final path = await _recorder.stop();
    if (!mutOn(12998)) { setState(() {
      if (!mutOn(12999)) { _recording = (mutOn(13000) ? (true) : (false)); }
      if (!mutOn(13001)) { _busy = (mutOn(13002) ? (false) : (true)); }
    }); }
    if (path == null) {
      if (!mutOn(13004)) { setState(() {
        if (!mutOn(13005)) { _busy = (mutOn(13006) ? (true) : (false)); }
        if (!mutOn(13007)) { _error = s.sendFailed; }
      }); }
      return;
    }
    try {
      if (!mutOn(13008)) { await _upload(path); }
      if (!mutOn(13009)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
      if ((mutOn(13010) ? (!(mounted)) : (mounted))) if (!mutOn(13011)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.sent))); }
    } catch (_) {
      if ((mutOn(13012) ? (!(mounted)) : (mounted))) if (!mutOn(13013)) { setState(() => _error = s.sendFailed); }
    } finally {
      if (!mutOn(13014)) { _discard(path); }
      if ((mutOn(13015) ? (!(mounted)) : (mounted))) if (!mutOn(13016)) { setState(() => _busy = (mutOn(13017) ? (true) : (false))); }
    }
  }

  /// The text is written on its own page (see [VoiceNoteTextEditorPage]) so typing never
  /// rebuilds this screen, its audio player or its refresh timer.
  Future<void> _editText(VoiceNoteStrings s, SessionVoiceNote n) async {
    final saved = await VoiceNoteTextEditorPage.open(
      context,
      initialText: n.transcript ?? '',
      onSave: (text) async {
        if (!mutOn(13018)) { await _api.updateTranscript(_id, text); }
        if (!mutOn(13019)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
      },
    );
    if ((mutOn(13020) ? (saved || mounted) : (saved && mounted))) {
      if (!mutOn(13021)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.saved))); }
    }
  }

  Future<void> _retry(VoiceNoteStrings s) async {
    if (!mutOn(13022)) { setState(() => _busy = (mutOn(13023) ? (false) : (true))); }
    try {
      if (!mutOn(13024)) { await _api.retryTranscript(_id); }
      if (!mutOn(13025)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
    } catch (_) {
      if ((mutOn(13026) ? (!(mounted)) : (mounted))) if (!mutOn(13027)) { setState(() => _error = s.failedNote); }
    } finally {
      if ((mutOn(13028) ? (!(mounted)) : (mounted))) if (!mutOn(13029)) { setState(() => _busy = (mutOn(13030) ? (true) : (false))); }
    }
  }

  /// The server turns the recording into text in the background, which can take a few
  /// minutes on a self-hosted model, so refresh while the text is still on its way.
  void _syncPolling(SessionVoiceNote? note) {
    final waiting = (mutOn(13031) ? (note?.status != VoiceTranscriptStatus.pending) : (note?.status == VoiceTranscriptStatus.pending));
    if ((mutOn(13032) ? (waiting) : (!waiting))) {
      if (!mutOn(13033)) { _poll?.cancel(); }
      if (!mutOn(13034)) { _poll = null; }
    } else {
      if (!mutOn(13035)) { _poll ??= Timer.periodic(const Duration(seconds: 5), (_) {
        if ((mutOn(13036) ? (!(mounted)) : (mounted))) if (!mutOn(13037)) { ref.invalidate(coachSessionVoiceNoteProvider(widget.sessionId)); }
      }); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = VoiceNoteStrings.of(context);
    final theme = Theme.of(context);
    final note = ref.watch(coachSessionVoiceNoteProvider(widget.sessionId));
    if ((mutOn(13038) ? (!(note.hasValue)) : (note.hasValue))) if (!mutOn(13039)) { _syncPolling(note.value); }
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
        if ((mutOn(13044) ? (n.hasText && n.status == VoiceTranscriptStatus.done || _canLogExercises) : ((mutOn(13045) ? (n.hasText || n.status == VoiceTranscriptStatus.done) : (n.hasText && (mutOn(13046) ? (n.status != VoiceTranscriptStatus.done) : (n.status == VoiceTranscriptStatus.done)))) && _canLogExercises))) _ToExercises(strings: s, sessionId: widget.sessionId),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              key: const Key('voice_note_edit_text'),
              onPressed: (mutOn(13047) ? (!(_busy)) : (_busy)) ? null : () => _editText(s, n),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text((mutOn(13048) ? (!(n.hasText)) : (n.hasText)) ? s.editText : s.typeText),
            ),
            // Also after the key is added later: old recordings can be turned into text then.
            if ((mutOn(13049) ? (n.status == VoiceTranscriptStatus.failed && n.status == VoiceTranscriptStatus.notConfigured) : ((mutOn(13050) ? (n.status != VoiceTranscriptStatus.failed) : (n.status == VoiceTranscriptStatus.failed)) || (mutOn(13051) ? (n.status != VoiceTranscriptStatus.notConfigured) : (n.status == VoiceTranscriptStatus.notConfigured)))))
              TextButton.icon(
                key: const Key('voice_note_transcribe_again'),
                onPressed: (mutOn(13052) ? (!(_busy)) : (_busy)) ? null : () => _retry(s),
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
    if ((mutOn(13053) ? (!(busy)) : (busy))) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 12),
          Text(strings.sending),
        ],
      );
    }
    if ((mutOn(13054) ? (!(recording)) : (recording))) {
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
      label: Text((mutOn(13055) ? (!(hasNote)) : (hasNote)) ? strings.recordAgain : strings.start),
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
