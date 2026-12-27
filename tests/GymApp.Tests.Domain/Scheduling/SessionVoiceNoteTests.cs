using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Scheduling;

/// <summary>pt.voice_session_log: one voice report per session, its text and its replacement.</summary>
public sealed class SessionVoiceNoteTests
{
    private static Session NewSession() => Session.Create(
        new SessionParticipants(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid()),
        new SessionSchedule(new DateOnly(2025, 6, 15), new TimeOnly(10, 0), 60),
        SessionType.PersonalTraining,
        "Upper body");

    private static VoiceRecording Recording(string key = "a.m4a", int seconds = 30) => new(key, "audio/mp4", seconds);

    [Fact]
    public void New_report_belongs_to_the_session_and_waits_for_text()
    {
        var session = NewSession();

        var note = SessionVoiceNote.Create(session, Recording());

        note.SessionId.Should().Be(session.Id);
        note.GymId.Should().Be(session.GymId);
        note.TrainerId.Should().Be(session.TrainerId);
        note.MemberId.Should().Be(session.MemberId);
        note.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Pending);
        note.Transcript.Should().BeNull();
    }

    [Fact]
    public void Text_is_trimmed_and_capped_and_a_hand_edit_is_marked()
    {
        var note = SessionVoiceNote.Create(NewSession(), Recording());

        note.SetTranscribed("  سكوات ٣ مجموعات  ");
        note.Transcript.Should().Be("سكوات ٣ مجموعات");
        note.TranscriptEdited.Should().BeFalse();

        note.EditTranscript(new string('x', SessionVoiceNote.MaxTranscriptLength + 50));
        note.Transcript!.Length.Should().Be(SessionVoiceNote.MaxTranscriptLength);
        note.TranscriptEdited.Should().BeTrue();
        note.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Done);
    }

    [Fact]
    public void Audio_version_changes_only_with_a_new_recording()
    {
        var note = SessionVoiceNote.Create(NewSession(), Recording("first.m4a"));
        var first = note.AudioVersion;

        note.SetTranscribed("سكوات");
        note.EditTranscript("سكوات ٣ مجموعات");
        note.MarkTranscriptPending();
        note.SetTranscriptionFailed(configured: true);
        note.AudioVersion.Should().Be(first);

        note.Replace(Recording("second.m4a"));
        note.AudioVersion.Should().NotBe(first);
    }

    [Fact]
    public void Failure_status_says_whether_the_server_has_a_key()
    {
        var note = SessionVoiceNote.Create(NewSession(), Recording());

        note.SetTranscriptionFailed(configured: false);
        note.TranscriptStatus.Should().Be(VoiceTranscriptStatus.NotConfigured);

        note.SetTranscriptionFailed(configured: true);
        note.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Failed);
    }

    [Fact]
    public void Retry_queues_the_report_again_and_keeps_the_coach_text()
    {
        var note = SessionVoiceNote.Create(NewSession(), Recording());
        note.EditTranscript("نص المدرب");

        note.MarkTranscriptPending();

        note.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Pending);
        note.Transcript.Should().Be("نص المدرب");
    }

    [Fact]
    public void Recording_again_replaces_the_audio_clears_the_text_and_returns_the_old_key()
    {
        var note = SessionVoiceNote.Create(NewSession(), Recording("old.m4a"));
        note.EditTranscript("old text, corrected by the coach");

        var old = note.Replace(Recording("new.m4a", seconds: 5000));

        old.Should().Be("old.m4a");
        note.StorageKey.Should().Be("new.m4a");
        note.DurationSeconds.Should().Be(SessionVoiceNote.MaxDurationSeconds);
        note.Transcript.Should().BeNull();
        note.TranscriptEdited.Should().BeFalse("the new recording's text is not the coach's edit");
        note.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Pending);
    }
}
