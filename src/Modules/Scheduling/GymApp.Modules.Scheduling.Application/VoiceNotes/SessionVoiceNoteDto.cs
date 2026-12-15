using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Application.VoiceNotes;

/// <summary>
/// pt.voice_session_log: the coach's voice report on a session. The audio is served from
/// <c>GET api/v1/scheduling/sessions/{sessionId}/voice-note/audio</c> to the trainer and member only.
/// TranscriptStatus: Pending | Done | Failed | NotConfigured.
/// </summary>
public sealed record SessionVoiceNoteDto(
    Guid Id,
    Guid SessionId,
    Guid TrainerId,
    Guid MemberId,
    int DurationSeconds,
    string ContentType,
    string? Transcript,
    string TranscriptStatus,
    bool TranscriptEdited,
    DateTime CreatedAt,
    DateTime? UpdatedAt)
{
    internal static SessionVoiceNoteDto From(SessionVoiceNote note) => new(
        note.Id,
        note.SessionId,
        note.TrainerId,
        note.MemberId,
        note.DurationSeconds,
        note.ContentType,
        note.Transcript,
        note.TranscriptStatus.ToString(),
        note.TranscriptEdited,
        note.CreatedAt,
        note.UpdatedAt);
}

/// <summary>Where the audio file is, for the endpoint that streams it.</summary>
public sealed record SessionVoiceAudioRef(string StorageKey);
