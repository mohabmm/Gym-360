using FluentValidation;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Application.VoiceNotes;

/// <summary>The session's coach records (or re-records) the voice report; the old audio is replaced.</summary>
public sealed record RecordSessionVoiceNoteCommand(
    Guid SessionId,
    Guid TrainerId,
    Stream Content,
    int DurationSeconds) : ICommand<SessionVoiceNoteDto>;

/// <summary>The coach fixes or types the report's text by hand.</summary>
public sealed record UpdateSessionVoiceTranscriptCommand(
    Guid SessionId,
    Guid TrainerId,
    string Transcript) : ICommand<SessionVoiceNoteDto>;

/// <summary>The coach asks to turn the saved audio into text again (after a failure or once a key is set).</summary>
public sealed record RetrySessionVoiceTranscriptCommand(
    Guid SessionId,
    Guid TrainerId) : ICommand<SessionVoiceNoteDto>;

/// <summary>The session's trainer or member reads the report.</summary>
public sealed record GetSessionVoiceNoteQuery(
    Guid SessionId,
    Guid CallerId) : IQuery<SessionVoiceNoteDto>;

/// <summary>The session's trainer or member streams the audio.</summary>
public sealed record GetSessionVoiceAudioQuery(
    Guid SessionId,
    Guid CallerId) : IQuery<SessionVoiceAudioRef>;

internal sealed class RecordSessionVoiceNoteCommandValidator : AbstractValidator<RecordSessionVoiceNoteCommand>
{
    public RecordSessionVoiceNoteCommandValidator()
    {
        RuleFor(c => c.SessionId).NotEmpty();
        RuleFor(c => c.TrainerId).NotEmpty();
        RuleFor(c => c.DurationSeconds).InclusiveBetween(0, SessionVoiceNote.MaxDurationSeconds);
    }
}

internal sealed class UpdateSessionVoiceTranscriptCommandValidator : AbstractValidator<UpdateSessionVoiceTranscriptCommand>
{
    public UpdateSessionVoiceTranscriptCommandValidator()
    {
        RuleFor(c => c.SessionId).NotEmpty();
        RuleFor(c => c.TrainerId).NotEmpty();
        RuleFor(c => c.Transcript).NotEmpty().MaximumLength(SessionVoiceNote.MaxTranscriptLength);
    }
}
