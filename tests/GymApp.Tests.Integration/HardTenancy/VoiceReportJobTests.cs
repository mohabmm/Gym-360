using GymApp.Common.Application.Media;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// The job that turns coaches' voice reports into text. One report can take minutes, so the coach
/// may write or record again while the server is still listening to the old recording.
/// </summary>
public sealed class VoiceReportJobTests : HardTenancyTest, IDisposable
{
    // Minimal MP4/M4A header: size, "ftyp", brand "M4A ".
    private static readonly byte[] M4a =
    {
        0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x4D, 0x34, 0x41, 0x20,
        0x00, 0x00, 0x00, 0x00, 0x4D, 0x34, 0x41, 0x20, 0x6D, 0x70, 0x34, 0x32,
    };

    public VoiceReportJobTests(HardTenancyWebAppFactory factory) : base(factory) { }

    public void Dispose() => Factory.Transcriber.Answer = null;

    private void ServerHears(string text) => Factory.Transcriber.Answer = () => Task.FromResult(Result.Success(text));

    private Task ListenAsync() => RunJobAsync("SessionVoiceTranscriptionJob");

    private async Task<T> InGymAsync<T>(GymRegistration gym, Func<SchedulingDbContext, Task<T>> work)
    {
        using var scope = Factory.ScopeFor(gym);
        var scheduling = scope.ServiceProvider.GetRequiredService<SchedulingDbContext>();
        var result = await work(scheduling);
        await scheduling.SaveChangesAsync();
        return result;
    }

    private async Task<string> StoreAudioAsync(GymRegistration gym)
    {
        using var audio = new MemoryStream(M4a);
        var stored = await Factory.Services.GetRequiredService<IAudioStorage>().SaveAsync(new MediaUpload(gym.GymId, "voice-notes", audio));
        return stored.Value.Key;
    }

    private async Task<Guid> RecordAsync(GymRegistration gym)
    {
        var recording = new VoiceRecording(await StoreAudioAsync(gym), "audio/mp4", 30);
        return await InGymAsync(gym, scheduling =>
        {
            var session = Session.LogCompleted(
                new SessionParticipants(gym.GymId, Guid.NewGuid(), Guid.NewGuid()),
                new SessionSchedule(DateOnly.FromDateTime(DateTime.UtcNow), new TimeOnly(10, 0), 60),
                notes: null);
            var note = SessionVoiceNote.Create(session, recording);
            scheduling.AddRange(session, note);
            return Task.FromResult(note.Id);
        });
    }

    private Task<SessionVoiceNote> ReportAsync(GymRegistration gym, Guid id) =>
        InGymAsync(gym, scheduling => scheduling.SessionVoiceNotes.AsNoTracking().SingleAsync(n => n.Id == id));

    /// <summary>The coach does something to the report while the server is still listening to it.</summary>
    private void WhileTheServerListens(GymRegistration gym, Guid id, Action<SessionVoiceNote> coach) =>
        Factory.Transcriber.Answer = async () =>
        {
            await InGymAsync(gym, async scheduling =>
            {
                coach(await scheduling.SessionVoiceNotes.SingleAsync(n => n.Id == id));
                return 0;
            });
            return Result.Success("what the server heard");
        };

    [Fact]
    public async Task Waiting_reports_become_text_in_every_gym()
    {
        var (first, second) = (await OpenGymAsync(), await OpenGymAsync());
        var (one, two) = (await RecordAsync(first), await RecordAsync(second));
        ServerHears("  سكوات ٣ مجموعات  ");

        await ListenAsync();

        Factory.Transcriber.Heard.Should().Be(M4a.Length, "it listens to the whole recording");
        foreach (var report in new[] { await ReportAsync(first, one), await ReportAsync(second, two) })
        {
            report.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Done);
            report.Transcript.Should().Be("سكوات ٣ مجموعات");
            report.TranscriptEdited.Should().BeFalse();
        }
    }

    [Fact]
    public async Task Without_speech_to_text_reports_keep_waiting()
    {
        var gym = await OpenGymAsync();
        var id = await RecordAsync(gym);

        await ListenAsync();

        (await ReportAsync(gym, id)).TranscriptStatus.Should().Be(VoiceTranscriptStatus.Pending);
        await SqlAsync($"DELETE FROM {gym.SchemaPrefix}_scheduling.session_voice_notes");
    }

    [Fact]
    public async Task A_report_whose_recording_is_gone_is_marked_failed_and_the_next_one_still_gets_its_text()
    {
        var gym = await OpenGymAsync();
        var (lost, fine) = (await RecordAsync(gym), await RecordAsync(gym));
        await Factory.Services.GetRequiredService<IAudioStorage>().DeleteAsync((await ReportAsync(gym, lost)).StorageKey);
        ServerHears("ok");

        await ListenAsync();

        (await ReportAsync(gym, lost)).TranscriptStatus.Should().Be(VoiceTranscriptStatus.Failed);
        (await ReportAsync(gym, fine)).Transcript.Should().Be("ok");
    }

    [Fact]
    public async Task One_gym_without_the_reports_table_does_not_stop_the_others()
    {
        var (broken, healthy) = (await OpenGymAsync(), await OpenGymAsync());
        var id = await RecordAsync(healthy);
        ServerHears("ok");

        await using (await BrokenTable.TakeAsync(SqlAsync, $"{broken.SchemaPrefix}_scheduling", "session_voice_notes"))
            await ListenAsync();

        (await ReportAsync(healthy, id)).Transcript.Should().Be("ok");
    }

    [Fact]
    public async Task What_the_coach_types_while_the_server_listens_is_kept()
    {
        var gym = await OpenGymAsync();
        var id = await RecordAsync(gym);
        WhileTheServerListens(gym, id, report => report.EditTranscript("typed by the coach"));

        await ListenAsync();

        var report = await ReportAsync(gym, id);
        report.Transcript.Should().Be("typed by the coach");
        report.TranscriptEdited.Should().BeTrue();
    }

    [Fact]
    public async Task A_new_recording_made_while_the_server_listens_gets_its_own_text_not_the_old_ones()
    {
        var gym = await OpenGymAsync();
        var id = await RecordAsync(gym);
        var again = new VoiceRecording(await StoreAudioAsync(gym), "audio/mp4", 12);
        WhileTheServerListens(gym, id, report => report.Replace(again));

        await ListenAsync();

        var waiting = await ReportAsync(gym, id);
        waiting.TranscriptStatus.Should().Be(VoiceTranscriptStatus.Pending);
        waiting.Transcript.Should().BeNull();
        ServerHears("the new one");
        await ListenAsync();
        (await ReportAsync(gym, id)).Transcript.Should().Be("the new one");
    }
}
