using GymApp.Common.Domain;

namespace GymApp.Common.Application.Speech;

/// <summary>
/// Turns a short voice recording into text. The provider and its key come from configuration
/// (<c>Speech:*</c>); with no key, <see cref="IsConfigured"/> is false and callers keep the audio only.
/// </summary>
public interface ISpeechTranscriber
{
    bool IsConfigured { get; }

    Task<Result<string>> TranscribeAsync(SpeechAudio audio, CancellationToken cancellationToken = default);
}

/// <summary>Language is an ISO-639-1 code, e.g. "ar" (Egyptian Arabic is sent as "ar" with a hint).</summary>
public sealed record SpeechAudio(byte[] Content, string ContentType, string FileName, string Language);

public static class SpeechErrors
{
    public static readonly Error NotConfigured =
        new("Speech.NotConfigured", "Speech to text is not set up on this server.");

    public static readonly Error Failed =
        new("Speech.Failed", "The recording could not be turned into text.");
}
