using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Application.VoiceNotes;

/// <summary>
/// pt.voice_session_log: the coach's voice report on a session. The audio is served from
/// <c>GET api/v1/scheduling/sessions/{sessionId}/voice-note/audio</c> to the trainer and member only.
/// TranscriptStatus: Pending | Done | Failed | NotConfigured.
/// </summary>
public sealed record SessionVoiceNoteDto
{
    public Guid Id { get; init; }
    public Guid SessionId { get; init; }
    public Guid TrainerId { get; init; }
    public Guid MemberId { get; init; }
    public int DurationSeconds { get; init; }
    public string ContentType { get; init; } = string.Empty;
    public string? Transcript { get; init; }
    public string TranscriptStatus { get; init; } = string.Empty;
    public bool TranscriptEdited { get; init; }
    public DateTime CreatedAt { get; init; }
    public DateTime? UpdatedAt { get; init; }

    /// <summary>Changes only when the recording is replaced; the apps key their audio cache on it.</summary>
    public string AudioVersion { get; init; } = string.Empty;

    internal static SessionVoiceNoteDto From(SessionVoiceNote note) => new()
    {
        Id = note.Id,
        SessionId = note.SessionId,
        TrainerId = note.TrainerId,
        MemberId = note.MemberId,
        DurationSeconds = note.DurationSeconds,
        ContentType = note.ContentType,
        Transcript = note.Transcript,
        TranscriptStatus = note.TranscriptStatus.ToString(),
        TranscriptEdited = note.TranscriptEdited,
        CreatedAt = note.CreatedAt,
        UpdatedAt = note.UpdatedAt,
        AudioVersion = note.AudioVersion,
    };
}

/// <summary>Where the audio file is, for the endpoint that streams it.</summary>
public sealed record SessionVoiceAudioRef(string StorageKey);
