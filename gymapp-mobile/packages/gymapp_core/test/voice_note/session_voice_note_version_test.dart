import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The player reloads the recording whenever `version` changes. Saving an edited text used to
/// change it (the server's updatedAt moves), so the whole recording was fetched again and the
/// screen stalled. `version` now follows the server's audioVersion, which only a new recording changes.
void main() {
  Map<String, dynamic> json({String? audioVersion, String updatedAt = '2026-12-22T04:00:00Z', String? transcript}) => {
        'id': 'note-1',
        'sessionId': '11111111-1111-1111-1111-111111111111',
        'durationSeconds': 13,
        'contentType': 'audio/mp4',
        'transcript': transcript,
        'transcriptStatus': 'Done',
        'transcriptEdited': transcript != null,
        'createdAt': '2026-12-16T16:15:00Z',
        'updatedAt': updatedAt,
        if (audioVersion != null) 'audioVersion': audioVersion,
      };

  test('editing the text keeps the audio version', () {
    final before = SessionVoiceNote.fromJson(json(audioVersion: 'ABC123'));
    final after = SessionVoiceNote.fromJson(json(audioVersion: 'ABC123', updatedAt: '2026-12-22T04:30:00Z', transcript: 'بنش بريس'));

    expect(after.version, before.version);
  });

  test('a new recording changes the audio version', () {
    final before = SessionVoiceNote.fromJson(json(audioVersion: 'ABC123'));
    final after = SessionVoiceNote.fromJson(json(audioVersion: 'DEF456'));

    expect(after.version, isNot(before.version));
  });

  test('an older server without audioVersion still gets a version from the last change', () {
    final note = SessionVoiceNote.fromJson(json());

    expect(note.version, DateTime.parse('2026-12-22T04:00:00Z').millisecondsSinceEpoch.toString());
  });
}
