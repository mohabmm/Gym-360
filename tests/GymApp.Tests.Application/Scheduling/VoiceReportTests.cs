using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Media;
using GymApp.Common.Application.Speech;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.VoiceNotes;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>The coach's voice report of a session: who records and who hears it, and that a recording is never lost.</summary>
public sealed class VoiceReportTests
{
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private readonly Session _session = Session.LogCompleted(
        new SessionParticipants(Guid.NewGuid(), Coach, Member),
        new SessionSchedule(new DateOnly(2026, 12, 1), new TimeOnly(18, 0), 60), notes: null);
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly ISessionVoiceNoteRepository _notes = Substitute.For<ISessionVoiceNoteRepository>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private readonly IAudioStorage _audio = Substitute.For<IAudioStorage>();
    private readonly ISpeechTranscriber _speech = Substitute.For<ISpeechTranscriber>();
    private readonly SessionVoiceNoteAccess _access;
    private readonly SessionVoiceTranscription _transcription;
    private SessionVoiceNote? _note;

    public VoiceReportTests()
    {
        var sessions = Substitute.For<ISessionRepository>();
        sessions.GetByIdAsync(_session.Id, Arg.Any<CancellationToken>()).Returns(_session);
        _notes.GetBySessionAsync(_session.Id, Arg.Any<CancellationToken>()).Returns(_ => _note);
        _notes.AddAsync(Arg.Do<SessionVoiceNote>(n => _note = n), Arg.Any<CancellationToken>());
        TheGymHasIt(on: true);
        _speech.IsConfigured.Returns(true);
        StoredAs("first.m4a");
        _access = new SessionVoiceNoteAccess(sessions, _notes, _flags);
        _transcription = new SessionVoiceTranscription(_speech, _unitOfWork);
    }

    private void TheGymHasIt(bool on) =>
        _flags.IsEnabledAsync(_session.GymId, FeatureKeys.PtVoiceSessionLog, Arg.Any<CancellationToken>()).Returns(on);

    private void StoredAs(string key) =>
        _audio.SaveAsync(Arg.Any<MediaUpload>(), Arg.Any<CancellationToken>()).Returns(Result.Success(new StoredMedia(key, "audio/mp4", 3)));

    private Task<Result<SessionVoiceNoteDto>> Record(Guid by, int bytes = 3) =>
        new RecordSessionVoiceNoteCommandHandler(_access, _audio, _transcription)
            .Handle(new RecordSessionVoiceNoteCommand(_session.Id, by, new MemoryStream(new byte[bytes]), 40), default);

    private Task<Result<SessionVoiceNoteDto>> Read(Guid by) =>
        new GetSessionVoiceNoteQueryHandler(_access).Handle(new GetSessionVoiceNoteQuery(_session.Id, by), default);

    private Task<Result<SessionVoiceNoteDto>> Type(Guid by, string text) =>
        new UpdateSessionVoiceTranscriptCommandHandler(_access, _unitOfWork)
            .Handle(new UpdateSessionVoiceTranscriptCommand(_session.Id, by, text), default);

    private Task Transcribe(byte[]? audio = null) => _transcription.TranscribeAndSaveAsync(_note!, audio, default);

    private void SpeechAnswers(Result<string> text) =>
        _speech.TranscribeAsync(Arg.Any<SpeechAudio>(), Arg.Any<CancellationToken>()).Returns(text);

    private Task Saved(int times) => _unitOfWork.Received(times).SaveChangesAsync(Arg.Any<CancellationToken>());

    [Fact]
    public async Task The_coach_records_and_only_he_and_the_member_hear_it()
    {
        (await Record(by: Member)).Error.Should().Be(SchedulingErrors.VoiceNoteNotTrainer);
        (await Read(by: Member)).Error.Should().Be(SchedulingErrors.VoiceNoteNotFound);

        (await Record(by: Coach)).Value.TranscriptStatus.Should().Be("Pending");

        (await Read(by: Coach)).Value.DurationSeconds.Should().Be(40);
        (await Read(by: Member)).IsSuccess.Should().BeTrue();
        (await Read(by: Guid.NewGuid())).Error.Should().Be(SchedulingErrors.VoiceNoteNotParticipant);
        await Saved(1);
    }

    [Fact]
    public async Task Where_the_gym_has_it_off_no_one_records_or_hears()
    {
        await Record(by: Coach);
        TheGymHasIt(on: false);

        (await Record(by: Coach)).Error.Should().Be(SchedulingErrors.VoiceNoteDisabled);
        (await Read(by: Member)).Error.Should().Be(SchedulingErrors.VoiceNoteDisabled);
    }

    [Fact]
    public async Task Recording_again_replaces_the_report_and_deletes_the_old_sound()
    {
        await Record(by: Coach);
        await _audio.DidNotReceiveWithAnyArgs().DeleteAsync(default!, default);
        StoredAs("second.m4a");

        await Record(by: Coach);

        _note!.StorageKey.Should().Be("second.m4a");
        await _notes.Received(1).AddAsync(Arg.Any<SessionVoiceNote>(), Arg.Any<CancellationToken>());
        await _audio.Received(1).DeleteAsync("first.m4a", Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData(0, false)]
    [InlineData((int)AudioRules.MaxBytes, true)]
    [InlineData((int)AudioRules.MaxBytes + 1, false)]
    public async Task An_empty_or_too_big_recording_is_not_stored(int bytes, bool accepted)
    {
        (await Record(by: Coach, bytes)).IsSuccess.Should().Be(accepted);

        await _audio.Received(accepted ? 1 : 0).SaveAsync(Arg.Any<MediaUpload>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task The_sound_becomes_text()
    {
        await Record(by: Coach);
        SpeechAnswers(Result.Success("عمل بنش ٣ مجموعات"));

        await Transcribe([1, 2, 3]);

        (_note!.TranscriptStatus, _note.Transcript).Should().Be((VoiceTranscriptStatus.Done, "عمل بنش ٣ مجموعات"));
        await Saved(2);
    }

    [Fact]
    public async Task When_the_text_fails_the_coach_can_type_it_or_ask_again()
    {
        await Record(by: Coach);
        SpeechAnswers(Result.Failure<string>(new Error("Speech.Failed", "No answer.")));
        await Transcribe([1, 2, 3]);
        _note!.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Failed);

        var again = await new RetrySessionVoiceTranscriptCommandHandler(_access, _transcription)
            .Handle(new RetrySessionVoiceTranscriptCommand(_session.Id, Coach), default);
        again.Value.TranscriptStatus.Should().Be("Pending");

        (await Type(by: Member, "أنا")).IsFailure.Should().BeTrue();
        (await Type(by: Coach, "بنش")).Value.Transcript.Should().Be("بنش");
        await Saved(4);
    }

    [Fact]
    public async Task A_lost_sound_file_or_no_speech_service_says_so()
    {
        await Record(by: Coach);
        await Transcribe(audio: null);
        _note!.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Failed);

        _speech.IsConfigured.Returns(false);
        await Transcribe([1, 2, 3]);
        _note.TranscriptStatus.Should().Be(VoiceTranscriptStatus.NotConfigured);
        (await Record(by: Coach)).Value.TranscriptStatus.Should().Be("NotConfigured");
    }

    [Theory]
    [InlineData(0, 1, true)]
    [InlineData(600, 4000, true)]
    [InlineData(-1, 1, false)]
    [InlineData(601, 1, false)]
    [InlineData(0, 0, false)]
    [InlineData(0, 4001, false)]
    public void A_report_is_at_most_ten_minutes_and_4000_letters(int seconds, int letters, bool accepted)
    {
        var recording = new RecordSessionVoiceNoteCommandValidator()
            .Validate(new RecordSessionVoiceNoteCommand(_session.Id, Coach, Stream.Null, seconds));
        var text = new UpdateSessionVoiceTranscriptCommandValidator()
            .Validate(new UpdateSessionVoiceTranscriptCommand(_session.Id, Coach, new string('x', letters)));

        (recording.IsValid && text.IsValid).Should().Be(accepted);
    }
}
