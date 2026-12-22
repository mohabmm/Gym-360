using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Domain.Enums;

namespace GymApp.Modules.Scheduling.Domain.Entities;

/// <summary>
/// pt.voice_session_log: the coach's short voice report on one session, with its text.
/// One per session; recording again replaces the audio and the text.
/// </summary>
public sealed class SessionVoiceNote : Entity
{
    public const int MaxTranscriptLength = 4000;
    public const int MaxDurationSeconds = 600;

    private SessionVoiceNote() : base() { }

    private SessionVoiceNote(Guid id) : base(id) { }

    public Guid SessionId { get; private set; }
    public Guid GymId { get; private set; }
    public Guid TrainerId { get; private set; }
    public Guid MemberId { get; private set; }
    public string StorageKey { get; private set; } = default!;

    /// <summary>
    /// Changes only when the recording itself is replaced, not when its text or status changes,
    /// so the apps reload the audio only for a new recording.
    /// </summary>
    public string AudioVersion =>
        Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(StorageKey)))[..16];
    public string ContentType { get; private set; } = default!;
    public int DurationSeconds { get; private set; }
    public string? Transcript { get; private set; }
    public VoiceTranscriptStatus TranscriptStatus { get; private set; }

    /// <summary>True once the coach has edited the text by hand.</summary>
    public bool TranscriptEdited { get; private set; }

    public DateTime CreatedAt { get; private set; }
    public DateTime? UpdatedAt { get; private set; }

    public static SessionVoiceNote Create(Session session, VoiceRecording recording)
    {
        var note = new SessionVoiceNote(Guid.NewGuid())
        {
            SessionId = session.Id,
            GymId = session.GymId,
            TrainerId = session.TrainerId,
            MemberId = session.MemberId,
            CreatedAt = DateTime.UtcNow,
        };
        note.Write(recording);
        return note;
    }

    /// <summary>A new recording replaces the old one; returns the old storage key so its file can be deleted.</summary>
    public string Replace(VoiceRecording recording)
    {
        var old = StorageKey;
        Write(recording);
        UpdatedAt = DateTime.UtcNow;
        return old;
    }

    public void SetTranscribed(string text)
    {
        Transcript = Trim(text);
        TranscriptStatus = VoiceTranscriptStatus.Done;
        TranscriptEdited = false;
        UpdatedAt = DateTime.UtcNow;
    }

    /// <summary>Queued for speech to text again; the coach's text stays until a new one arrives.</summary>
    public void MarkTranscriptPending()
    {
        TranscriptStatus = VoiceTranscriptStatus.Pending;
        UpdatedAt = DateTime.UtcNow;
    }

    public void SetTranscriptionFailed(bool configured)
    {
        TranscriptStatus = configured ? VoiceTranscriptStatus.Failed : VoiceTranscriptStatus.NotConfigured;
        UpdatedAt = DateTime.UtcNow;
    }

    /// <summary>The coach fixes or writes the text by hand.</summary>
    public void EditTranscript(string text)
    {
        Transcript = Trim(text);
        TranscriptStatus = VoiceTranscriptStatus.Done;
        TranscriptEdited = true;
        UpdatedAt = DateTime.UtcNow;
    }

    private void Write(VoiceRecording recording)
    {
        StorageKey = recording.StorageKey;
        ContentType = recording.ContentType;
        DurationSeconds = Math.Clamp(recording.DurationSeconds, 0, MaxDurationSeconds);
        Transcript = null;
        TranscriptStatus = VoiceTranscriptStatus.Pending;
        TranscriptEdited = false;
    }

    private static string Trim(string text)
    {
        var trimmed = text.Trim();
        return trimmed.Length > MaxTranscriptLength ? trimmed[..MaxTranscriptLength] : trimmed;
    }
}

/// <summary>A saved audio file: where it is, its type and how long it is.</summary>
public sealed record VoiceRecording(string StorageKey, string ContentType, int DurationSeconds);
