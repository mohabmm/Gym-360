using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Media;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Speech;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;

namespace GymApp.Modules.Scheduling.Application.VoiceNotes;

/// <summary>Loads the session and checks the gym's flag and the caller's role for every voice-report call.</summary>
internal sealed class SessionVoiceNoteAccess
{
    private readonly ISessionRepository _sessions;
    private readonly IFeatureFlagService _flags;

    public SessionVoiceNoteAccess(ISessionRepository sessions, IFeatureFlagService flags)
    {
        _sessions = sessions;
        _flags = flags;
    }

    public async Task<Result<Session>> ForTrainerAsync(Guid sessionId, Guid callerId, CancellationToken cancellationToken)
    {
        var session = await LoadAsync(sessionId, cancellationToken);
        if (session.IsFailure)
            return session;
        if (session.Value.TrainerId != callerId)
            return Result.Failure<Session>(SchedulingErrors.VoiceNoteNotTrainer);
        return await EnabledAsync(session.Value, cancellationToken);
    }

    public async Task<Result<Session>> ForParticipantAsync(Guid sessionId, Guid callerId, CancellationToken cancellationToken)
    {
        var session = await LoadAsync(sessionId, cancellationToken);
        if (session.IsFailure)
            return session;
        if (session.Value.TrainerId != callerId && session.Value.MemberId != callerId)
            return Result.Failure<Session>(SchedulingErrors.VoiceNoteNotParticipant);
        return await EnabledAsync(session.Value, cancellationToken);
    }

    private async Task<Result<Session>> LoadAsync(Guid sessionId, CancellationToken cancellationToken)
    {
        var session = await _sessions.GetByIdAsync(sessionId, cancellationToken);
        return session is null
            ? Result.Failure<Session>(SchedulingErrors.SessionNotFound(sessionId))
            : Result.Success(session);
    }

    private async Task<Result<Session>> EnabledAsync(Session session, CancellationToken cancellationToken) =>
        await _flags.IsEnabledAsync(session.GymId, FeatureKeys.PtVoiceSessionLog, cancellationToken)
            ? Result.Success(session)
            : Result.Failure<Session>(SchedulingErrors.VoiceNoteDisabled);
}

/// <summary>Turns saved audio into text. A failure never fails the request: the audio stays and the coach can retry or type.</summary>
internal sealed class SessionVoiceTranscription
{
    private readonly ISpeechTranscriber _transcriber;

    public SessionVoiceTranscription(ISpeechTranscriber transcriber)
    {
        _transcriber = transcriber;
    }

    public async Task ApplyAsync(SessionVoiceNote note, byte[] audio, CancellationToken cancellationToken)
    {
        if (!_transcriber.IsConfigured)
        {
            note.SetTranscriptionFailed(configured: false);
            return;
        }

        var fileName = $"report.{AudioRules.ExtensionFor(note.ContentType)}";
        var text = await _transcriber.TranscribeAsync(new SpeechAudio(audio, note.ContentType, fileName, "ar"), cancellationToken);
        if (text.IsSuccess)
            note.SetTranscribed(text.Value);
        else
            note.SetTranscriptionFailed(configured: true);
    }
}

internal sealed class RecordSessionVoiceNoteCommandHandler : ICommandHandler<RecordSessionVoiceNoteCommand, SessionVoiceNoteDto>
{
    private const string Category = "voice-notes";

    private readonly SessionVoiceNoteAccess _access;
    private readonly ISessionVoiceNoteRepository _notes;
    private readonly IAudioStorage _audio;
    private readonly SessionVoiceTranscription _transcription;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public RecordSessionVoiceNoteCommandHandler(
        SessionVoiceNoteAccess access,
        ISessionVoiceNoteRepository notes,
        IAudioStorage audio,
        SessionVoiceTranscription transcription,
        ISchedulingUnitOfWork unitOfWork)
    {
        _access = access;
        _notes = notes;
        _audio = audio;
        _transcription = transcription;
        _unitOfWork = unitOfWork;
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
        var note = await _notes.GetBySessionAsync(session.Value.Id, cancellationToken);
        string? replacedKey = null;
        if (note is null)
        {
            note = SessionVoiceNote.Create(session.Value, recording);
            await _notes.AddAsync(note, cancellationToken);
        }
        else
        {
            replacedKey = note.Replace(recording);
        }

        await _transcription.ApplyAsync(note, bytes.Value, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        if (replacedKey is not null && replacedKey != stored.Value.Key)
            await _audio.DeleteAsync(replacedKey, cancellationToken);

        return Result.Success(SessionVoiceNoteDto.From(note));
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
    private readonly ISessionVoiceNoteRepository _notes;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public UpdateSessionVoiceTranscriptCommandHandler(
        SessionVoiceNoteAccess access,
        ISessionVoiceNoteRepository notes,
        ISchedulingUnitOfWork unitOfWork)
    {
        _access = access;
        _notes = notes;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<SessionVoiceNoteDto>> Handle(UpdateSessionVoiceTranscriptCommand request, CancellationToken cancellationToken)
    {
        var session = await _access.ForTrainerAsync(request.SessionId, request.TrainerId, cancellationToken);
        if (session.IsFailure)
            return Result.Failure<SessionVoiceNoteDto>(session.Error);

        var note = await _notes.GetBySessionAsync(session.Value.Id, cancellationToken);
        if (note is null)
            return Result.Failure<SessionVoiceNoteDto>(SchedulingErrors.VoiceNoteNotFound);

        note.EditTranscript(request.Transcript);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(SessionVoiceNoteDto.From(note));
    }
}

internal sealed class RetrySessionVoiceTranscriptCommandHandler : ICommandHandler<RetrySessionVoiceTranscriptCommand, SessionVoiceNoteDto>
{
    private readonly SessionVoiceNoteAccess _access;
    private readonly ISessionVoiceNoteRepository _notes;
    private readonly IAudioStorage _audio;
    private readonly SessionVoiceTranscription _transcription;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public RetrySessionVoiceTranscriptCommandHandler(
        SessionVoiceNoteAccess access,
        ISessionVoiceNoteRepository notes,
        IAudioStorage audio,
        SessionVoiceTranscription transcription,
        ISchedulingUnitOfWork unitOfWork)
    {
        _access = access;
        _notes = notes;
        _audio = audio;
        _transcription = transcription;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<SessionVoiceNoteDto>> Handle(RetrySessionVoiceTranscriptCommand request, CancellationToken cancellationToken)
    {
        var session = await _access.ForTrainerAsync(request.SessionId, request.TrainerId, cancellationToken);
        if (session.IsFailure)
            return Result.Failure<SessionVoiceNoteDto>(session.Error);

        var note = await _notes.GetBySessionAsync(session.Value.Id, cancellationToken);
        if (note is null)
            return Result.Failure<SessionVoiceNoteDto>(SchedulingErrors.VoiceNoteNotFound);

        var file = await _audio.OpenAsync(note.StorageKey, cancellationToken);
        if (file is null)
            return Result.Failure<SessionVoiceNoteDto>(SchedulingErrors.VoiceNoteNotFound);

        byte[] bytes;
        await using (file.Content)
        {
            using var memory = new MemoryStream();
            await file.Content.CopyToAsync(memory, cancellationToken);
            bytes = memory.ToArray();
        }

        await _transcription.ApplyAsync(note, bytes, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(SessionVoiceNoteDto.From(note));
    }
}

internal sealed class GetSessionVoiceNoteQueryHandler : IQueryHandler<GetSessionVoiceNoteQuery, SessionVoiceNoteDto>
{
    private readonly SessionVoiceNoteAccess _access;
    private readonly ISessionVoiceNoteRepository _notes;

    public GetSessionVoiceNoteQueryHandler(SessionVoiceNoteAccess access, ISessionVoiceNoteRepository notes)
    {
        _access = access;
        _notes = notes;
    }

    public async Task<Result<SessionVoiceNoteDto>> Handle(GetSessionVoiceNoteQuery request, CancellationToken cancellationToken)
    {
        var session = await _access.ForParticipantAsync(request.SessionId, request.CallerId, cancellationToken);
        if (session.IsFailure)
            return Result.Failure<SessionVoiceNoteDto>(session.Error);

        var note = await _notes.GetBySessionAsync(session.Value.Id, cancellationToken);
        return note is null
            ? Result.Failure<SessionVoiceNoteDto>(SchedulingErrors.VoiceNoteNotFound)
            : Result.Success(SessionVoiceNoteDto.From(note));
    }
}

internal sealed class GetSessionVoiceAudioQueryHandler : IQueryHandler<GetSessionVoiceAudioQuery, SessionVoiceAudioRef>
{
    private readonly SessionVoiceNoteAccess _access;
    private readonly ISessionVoiceNoteRepository _notes;

    public GetSessionVoiceAudioQueryHandler(SessionVoiceNoteAccess access, ISessionVoiceNoteRepository notes)
    {
        _access = access;
        _notes = notes;
    }

    public async Task<Result<SessionVoiceAudioRef>> Handle(GetSessionVoiceAudioQuery request, CancellationToken cancellationToken)
    {
        var session = await _access.ForParticipantAsync(request.SessionId, request.CallerId, cancellationToken);
        if (session.IsFailure)
            return Result.Failure<SessionVoiceAudioRef>(session.Error);

        var note = await _notes.GetBySessionAsync(session.Value.Id, cancellationToken);
        return note is null
            ? Result.Failure<SessionVoiceAudioRef>(SchedulingErrors.VoiceNoteNotFound)
            : Result.Success(new SessionVoiceAudioRef(note.StorageKey));
    }
}
