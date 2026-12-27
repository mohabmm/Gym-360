import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';

import '../constants/api_endpoints.dart';
import '../network/api_client.dart';
import '../network/api_exceptions.dart';
import '../types/entity_ids.dart';

/// Where a voice report's text stands (server `TranscriptStatus`).
enum VoiceTranscriptStatus { pending, done, failed, notConfigured }

/// pt.voice_session_log: the coach's short voice report on one session, with its text.
class SessionVoiceNote {
  final String id;
  final SessionId sessionId;

  /// The client the report is about.
  final String? memberId;
  final int durationSeconds;
  final String contentType;
  final String? transcript;
  final VoiceTranscriptStatus status;
  final bool transcriptEdited;
  final DateTime createdAt;
  final DateTime? updatedAt;

  /// From the server: changes only when the recording is replaced (not when its text changes).
  final String? audioVersion;

  const SessionVoiceNote({
    required this.id,
    required this.sessionId,
    required this.durationSeconds,
    required this.contentType,
    required this.transcript,
    required this.status,
    required this.transcriptEdited,
    required this.createdAt,
    this.memberId,
    this.updatedAt,
    this.audioVersion,
  });

  bool get hasText => (mutOn(3414) ? ((transcript ?? '').trim().isEmpty) : (((mutOn(3415) ? (('')) : (transcript ?? ''))).trim().isNotEmpty));

  /// Changes whenever the audio is replaced, so a cached file is never stale. It must not change
  /// when only the text or its status changes: the player then reloads the whole recording, which
  /// made saving an edited text stall. Older servers send no audioVersion, so fall back to the
  /// time the report was last changed.
  String get version {
    final audio = audioVersion;
    if (audio != null && (mutOn(3418) ? (audio.isEmpty) : (audio.isNotEmpty))) return audio;
    return (updatedAt ?? createdAt).millisecondsSinceEpoch.toString();
  }

  String get fileExtension => switch (contentType) {
        'audio/ogg' => 'ogg',
        'audio/webm' => 'webm',
        'audio/wav' => 'wav',
        'audio/mpeg' => 'mp3',
        'audio/aac' => 'aac',
        _ => 'm4a',
      };

  factory SessionVoiceNote.fromJson(Map<String, dynamic> json) => SessionVoiceNote(
        id: json['id'] as String,
        sessionId: SessionId(json['sessionId'] as String),
        memberId: json['memberId'] as String?,
        durationSeconds: (mutOn(3420) ? ((0)) : ((json['durationSeconds'] as num?)?.toInt() ?? (mutOn(3421) ? (1) : (0)))),
        contentType: (mutOn(3422) ? (('audio/mp4')) : (json['contentType'] as String? ?? 'audio/mp4')),
        transcript: json['transcript'] as String?,
        status: _status(json['transcriptStatus'] as String?),
        transcriptEdited: (mutOn(3423) ? ((false)) : (json['transcriptEdited'] as bool? ?? (mutOn(3424) ? (true) : (false)))),
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: json['updatedAt'] == null ? null : DateTime.parse(json['updatedAt'] as String),
        audioVersion: json['audioVersion'] as String?,
      );

  static VoiceTranscriptStatus _status(String? value) => switch (value) {
        'Done' => VoiceTranscriptStatus.done,
        'Failed' => VoiceTranscriptStatus.failed,
        'NotConfigured' => VoiceTranscriptStatus.notConfigured,
        _ => VoiceTranscriptStatus.pending,
      };
}

/// A short, non-sensitive line on why a voice-report call failed (status and server error code),
/// shown under the friendly message so a screenshot tells us where it broke.
String voiceNoteErrorDetail(Object error) {
  if (error is ApiException) {
    return [(mutOn(3427) ? (('no status')) : (error.statusCode?.toString() ?? 'no status')), if (error.errorCode != null) error.errorCode!].join(' · ');
  }
  return error.runtimeType.toString();
}

/// Calls for the voice report of one session (trainer and trainee apps).
class SessionVoiceNoteApi {
  final ApiClient _client;

  const SessionVoiceNoteApi(this._client);

  /// The report, or null when the coach has not recorded one.
  Future<SessionVoiceNote?> get(SessionId sessionId) async {
    try {
      return await _client.get(
        ApiEndpoints.sessionVoiceNote(sessionId),
        parser: (data) => SessionVoiceNote.fromJson(data as Map<String, dynamic>),
      );
    } on ApiException catch (e) {
      if ((mutOn(3429) ? (e.statusCode != 404) : (e.statusCode == (mutOn(3430) ? (405) : (404))))) return null;
      if (!mutOn(3431)) { rethrow; }
    }
  }

  /// The coach's recording (multipart field "file"); replaces an earlier one.
  Future<SessionVoiceNote> upload(SessionId sessionId, {required String filePath, required int durationSeconds}) async {
    final name = (mutOn(3432) ? (filePath.split(RegExp(r'[\\/]')).first) : (filePath.split(RegExp(r'[\\/]')).last));
    return _send(sessionId, await MultipartFile.fromFile(filePath, filename: name), durationSeconds);
  }

  /// Same as [upload], from bytes already in memory (the web, where a recording is no file).
  Future<SessionVoiceNote> uploadBytes(
    SessionId sessionId, {
    required List<int> bytes,
    required String fileName,
    required int durationSeconds,
  }) =>
      _send(sessionId, MultipartFile.fromBytes(bytes, filename: fileName), durationSeconds);

  Future<SessionVoiceNote> _send(SessionId sessionId, MultipartFile file, int durationSeconds) {
    final form = FormData.fromMap({'file': file, 'durationSeconds': durationSeconds.toString()});
    return _client.upload(
      ApiEndpoints.sessionVoiceNote(sessionId),
      formData: form,
      parser: (data) => SessionVoiceNote.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<List<int>> audio(SessionId sessionId) => _client.getBytes(ApiEndpoints.sessionVoiceNoteAudio(sessionId));

  Future<SessionVoiceNote> updateTranscript(SessionId sessionId, String transcript) => _client.put(
        ApiEndpoints.sessionVoiceNoteTranscript(sessionId),
        data: {'transcript': transcript},
        parser: (data) => SessionVoiceNote.fromJson(data as Map<String, dynamic>),
      );

  Future<SessionVoiceNote> retryTranscript(SessionId sessionId) => _client.post(
        ApiEndpoints.sessionVoiceNoteTranscribe(sessionId),
        parser: (data) => SessionVoiceNote.fromJson(data as Map<String, dynamic>),
      );
}
