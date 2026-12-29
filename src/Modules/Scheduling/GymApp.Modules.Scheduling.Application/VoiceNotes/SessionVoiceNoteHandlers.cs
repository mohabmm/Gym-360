using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Media;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Speech;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Scheduling.Application.VoiceNotes;

/// <summary>Loads the session and checks the gym's flag and the caller's role for every voice-report call.</summary>
internal sealed class SessionVoiceNoteAccess
{
    private readonly ISessionRepository _sessions;
    private readonly ISessionVoiceNoteRepository _notes;
    private readonly IFeatureFlagService _flags;

    public SessionVoiceNoteAccess(ISessionRepository sessions, ISessionVoiceNoteRepository notes, IFeatureFlagService flags)
    {
        _sessions = sessions;
        _notes = notes;
        _flags = flags;
    }

    /// <summary>The session, when the caller is its coach and the gym has the pilot on.</summary>
    public Task<Result<Session>> ForTrainerAsync(Guid sessionId, Guid callerId, CancellationToken cancellationToken) =>
        CheckAsync(sessionId, s => s.TrainerId == callerId, SchedulingErrors.VoiceNoteNotTrainer, cancellationToken);

    /// <summary>The session's voice report, for its coach (changes).</summary>
    public async Task<Result<SessionVoiceNote>> NoteForTrainerAsync(Guid sessionId, Guid callerId, CancellationToken cancellationToken) =>
        await NoteAsync(await ForTrainerAsync(sessionId, callerId, cancellationToken), cancellationToken);

    /// <summary>The session's voice report, for its coach or its member (reads).</summary>
    public async Task<Result<SessionVoiceNote>> NoteForParticipantAsync(Guid sessionId, Guid callerId, CancellationToken cancellationToken) =>
        await NoteAsync(
            await CheckAsync(sessionId, s => s.TrainerId == callerId || s.MemberId == callerId,
                SchedulingErrors.VoiceNoteNotParticipant, cancellationToken),
            cancellationToken);

    /// <summary>The existing report for <paramref name="session"/>, or null.</summary>
    public Task<SessionVoiceNote?> FindAsync(Session session, CancellationToken cancellationToken) =>
        _notes.GetBySessionAsync(session.Id, cancellationToken);

    public Task AddAsync(SessionVoiceNote note, CancellationToken cancellationToken) => _notes.AddAsync(note, cancellationToken);

    private async Task<Result<Session>> CheckAsync(Guid sessionId, Func<Session, bool> allowed, Error denied, CancellationToken cancellationToken)
    {
        var session = await _sessions.GetByIdAsync(sessionId, cancellationToken);
        if (session is null)
            return Result.Failure<Session>(SchedulingErrors.SessionNotFound(sessionId));
        if (!allowed(session))
            return Result.Failure<Session>(denied);
        return await _flags.IsEnabledAsync(session.GymId, FeatureKeys.PtVoiceSessionLog, cancellationToken)
            ? Result.Success(session)
            : Result.Failure<Session>(SchedulingErrors.VoiceNoteDisabled);
    }

    private async Task<Result<SessionVoiceNote>> NoteAsync(Result<Session> session, CancellationToken cancellationToken)
    {
        if (session.IsFailure)
            return Result.Failure<SessionVoiceNote>(session.Error);
        var note = await FindAsync(session.Value, cancellationToken);
        return note is null
            ? Result.Failure<SessionVoiceNote>(SchedulingErrors.VoiceNoteNotFound)
            : Result.Success(note);
    }
}

/// <summary>
/// Speech to text for voice reports. Requests only queue the work (status Pending) so an upload
/// never waits on a slow model; <c>SessionVoiceTranscriptionJob</c> does the transcription in the
/// background. A failure never loses the recording: the coach can retry or type the text.
/// </summary>
internal sealed class SessionVoiceTranscription
{
    private readonly ISpeechTranscriber _transcriber;
    private readonly ISessionVoiceNoteRepository _notes;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public SessionVoiceTranscription(
        ISpeechTranscriber transcriber, ISessionVoiceNoteRepository notes, ISchedulingUnitOfWork unitOfWork)
    {
        _transcriber = transcriber;
        _notes = notes;
        _unitOfWork = unitOfWork;
    }

    public bool IsConfigured => _transcriber.IsConfigured;

    /// <summary>Pending when speech to text is set up (the background job picks it up), NotConfigured otherwise. Saves.</summary>
    public async Task<SessionVoiceNoteDto> QueueAndSaveAsync(SessionVoiceNote note, CancellationToken cancellationToken)
    {
        if (_transcriber.IsConfigured)
            note.MarkTranscriptPending();
        else
            note.SetTranscriptionFailed(configured: false);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return SessionVoiceNoteDto.From(note);
    }

    /// <summary>
    /// Background job: turns the audio into text now and saves the result. That can take minutes, so
    /// the report is read again afterwards: when the coach has written the text themself or recorded
    /// again in the meantime, the old recording's text is dropped.
    /// </summary>
    public async Task TranscribeAndSaveAsync(SessionVoiceNote note, byte[]? audio, CancellationToken cancellationToken)
    {
        var recording = note.StorageKey;
        var text = await TextOfAsync(note, audio, cancellationToken);

        await _notes.ReloadAsync(note, cancellationToken);
        if (note.StorageKey != recording || note.TranscriptStatus != VoiceTranscriptStatus.Pending)
            return;

        if (text.IsSuccess)
            note.SetTranscribed(text.Value);
        else
            note.SetTranscriptionFailed(_transcriber.IsConfigured);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }

    private async Task<Result<string>> TextOfAsync(SessionVoiceNote note, byte[]? audio, CancellationToken cancellationToken)
    {
        if (audio is null || !IsConfigured)
            return Result.Failure<string>(SpeechErrors.Failed);

        var fileName = $"report.{AudioRules.ExtensionFor(note.ContentType)}";
        return await _transcriber.TranscribeAsync(new SpeechAudio(audio, note.ContentType, fileName, "ar"), cancellationToken);
    }
}

internal sealed class RecordSessionVoiceNoteCommandHandler : ICommandHandler<RecordSessionVoiceNoteCommand, SessionVoiceNoteDto>
{
    private const string Category = "voice-notes";

    private readonly SessionVoiceNoteAccess _access;
    private readonly IAudioStorage _audio;
    private readonly SessionVoiceTranscription _transcription;

    private readonly IIntegrationEventPublisher _integrationEvents;

    public RecordSessionVoiceNoteCommandHandler(
        SessionVoiceNoteAccess access, IAudioStorage audio, SessionVoiceTranscription transcription, IIntegrationEventPublisher integrationEvents)
    {
        _integrationEvents = integrationEvents;
        _access = access;
        _audio = audio;
        _transcription = transcription;
    }

    public async Task<Result<SessionVoiceNoteDto>> Handle(RecordSessionVoiceNoteCommand request, CancellationToken cancellationToken)
    {
        var session = await _access.ForTrainerAsync(request.SessionId, request.TrainerId, cancellationToken);
        if (session.IsFailure)
            return Result.Failure<SessionVoiceNoteDto>(session.Error);

        var bytes = await ReadBoundedAsync(request.Content, cancellationToken);
        if (bytes.IsFailure)
            return Result.Failure<SessionVoiceNoteDto>(bytes.Error);

        using var copy = new MemoryStream(bytes.Value, writable: false);
        var stored = await _audio.SaveAsync(new MediaUpload(session.Value.GymId, Category, copy), cancellationToken);
        if (stored.IsFailure)
            return Result.Failure<SessionVoiceNoteDto>(stored.Error);

        var recording = new VoiceRecording(stored.Value.Key, stored.Value.ContentType, request.DurationSeconds);
        var (note, replacedKey) = await UpsertAsync(session.Value, recording, cancellationToken);
        if (replacedKey is null)
            _integrationEvents.Enqueue(new SessionVoiceReportLeftIntegrationEvent(
                session.Value.Id, session.Value.TrainerId, session.Value.MemberId, session.Value.GymId));
        var dto = await _transcription.QueueAndSaveAsync(note, cancellationToken);

        if (replacedKey is not null && replacedKey != stored.Value.Key)
            await _audio.DeleteAsync(replacedKey, cancellationToken);

        return Result.Success(dto);
    }

    /// <summary>Creates the session's report, or replaces its recording; returns the old file's key to delete.</summary>
    private async Task<(SessionVoiceNote Note, string? ReplacedKey)> UpsertAsync(
        Session session, VoiceRecording recording, CancellationToken cancellationToken)
    {
        var note = await _access.FindAsync(session, cancellationToken);
        if (note is not null)
            return (note, note.Replace(recording));

        note = SessionVoiceNote.Create(session, recording);
        await _access.AddAsync(note, cancellationToken);
        return (note, null);
    }

    private static async Task<Result<byte[]>> ReadBoundedAsync(Stream content, CancellationToken cancellationToken)
    {
        using var memory = new MemoryStream();
        var chunk = new byte[81920];
        int read;
        while ((read = await content.ReadAsync(chunk, cancellationToken)) > 0)
        {
            if (memory.Length + read > AudioRules.MaxBytes)
                return Result.Failure<byte[]>(AudioRules.TooLarge);
            memory.Write(chunk, 0, read);
        }

        return memory.Length == 0 ? Result.Failure<byte[]>(AudioRules.Empty) : Result.Success(memory.ToArray());
    }
}

internal sealed class UpdateSessionVoiceTranscriptCommandHandler : ICommandHandler<UpdateSessionVoiceTranscriptCommand, SessionVoiceNoteDto>
{
    private readonly SessionVoiceNoteAccess _access;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public UpdateSessionVoiceTranscriptCommandHandler(SessionVoiceNoteAccess access, ISchedulingUnitOfWork unitOfWork)
    {
        _access = access;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<SessionVoiceNoteDto>> Handle(UpdateSessionVoiceTranscriptCommand request, CancellationToken cancellationToken)
    {
        var note = await _access.NoteForTrainerAsync(request.SessionId, request.TrainerId, cancellationToken);
        if (note.IsFailure)
            return Result.Failure<SessionVoiceNoteDto>(note.Error);

        note.Value.EditTranscript(request.Transcript);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(SessionVoiceNoteDto.From(note.Value));
    }
}

internal sealed class RetrySessionVoiceTranscriptCommandHandler : ICommandHandler<RetrySessionVoiceTranscriptCommand, SessionVoiceNoteDto>
{
    private readonly SessionVoiceNoteAccess _access;
    private readonly SessionVoiceTranscription _transcription;

    public RetrySessionVoiceTranscriptCommandHandler(SessionVoiceNoteAccess access, SessionVoiceTranscription transcription)
    {
        _access = access;
        _transcription = transcription;
    }

    public async Task<Result<SessionVoiceNoteDto>> Handle(RetrySessionVoiceTranscriptCommand request, CancellationToken cancellationToken)
    {
        var note = await _access.NoteForTrainerAsync(request.SessionId, request.TrainerId, cancellationToken);
        return note.IsSuccess
            ? Result.Success(await _transcription.QueueAndSaveAsync(note.Value, cancellationToken))
            : Result.Failure<SessionVoiceNoteDto>(note.Error);
    }
}

internal sealed class GetSessionVoiceNoteQueryHandler : IQueryHandler<GetSessionVoiceNoteQuery, SessionVoiceNoteDto>
{
    private readonly SessionVoiceNoteAccess _access;

    public GetSessionVoiceNoteQueryHandler(SessionVoiceNoteAccess access) => _access = access;

    public async Task<Result<SessionVoiceNoteDto>> Handle(GetSessionVoiceNoteQuery request, CancellationToken cancellationToken)
    {
        var note = await _access.NoteForParticipantAsync(request.SessionId, request.CallerId, cancellationToken);
        return note.IsSuccess
            ? Result.Success(SessionVoiceNoteDto.From(note.Value))
            : Result.Failure<SessionVoiceNoteDto>(note.Error);
    }
}

internal sealed class GetSessionVoiceAudioQueryHandler : IQueryHandler<GetSessionVoiceAudioQuery, SessionVoiceAudioRef>
{
    private readonly SessionVoiceNoteAccess _access;

    public GetSessionVoiceAudioQueryHandler(SessionVoiceNoteAccess access) => _access = access;

    public async Task<Result<SessionVoiceAudioRef>> Handle(GetSessionVoiceAudioQuery request, CancellationToken cancellationToken)
    {
        var note = await _access.NoteForParticipantAsync(request.SessionId, request.CallerId, cancellationToken);
        return note.IsSuccess
            ? Result.Success(new SessionVoiceAudioRef(note.Value.StorageKey))
            : Result.Failure<SessionVoiceAudioRef>(note.Error);
    }
}
