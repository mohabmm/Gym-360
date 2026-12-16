namespace GymApp.Modules.Scheduling.Domain.Enums;

/// <summary>Where a voice report's text stands.</summary>
public enum VoiceTranscriptStatus
{
    /// <summary>Saved, text not produced yet.</summary>
    Pending = 0,
    Done = 1,
    /// <summary>The speech-to-text call failed; the coach can retry or type it.</summary>
    Failed = 2,
    /// <summary>No speech-to-text key on the server: audio only until the coach types it.</summary>
    NotConfigured = 3,
}
